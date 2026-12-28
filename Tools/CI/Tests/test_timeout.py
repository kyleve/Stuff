"""Exercise the CI deadline with real, bounded process groups."""

from contextlib import redirect_stderr
import io
import os
import select
import signal
import subprocess
import sys
from textwrap import dedent
import unittest
from unittest.mock import patch

from Tools import process_group
from Tools.repository import repository_root


def timed(*command, seconds=5):
    wrapper = [sys.executable, "-B", "-S", "-m", "Tools.CI.timeout", str(seconds)]
    return subprocess.Popen(
        [*wrapper, *command],
        cwd=repository_root(__file__),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )


class TimedCommandTests(unittest.TestCase):
    def test_success_cannot_leave_a_writer_for_the_next_step(self):
        # Close the pipes so waiting for the wrapper cannot also wait for sleep.
        with timed("/bin/bash", "-c", "sleep 20 >/dev/null 2>&1 & echo $!") as command:
            pid, error = command.communicate(timeout=10)
            self.assertEqual(command.returncode, 0, error)
            with self.assertRaises(ProcessLookupError):
                os.kill(int(pid), 0)

    def test_terminated_leader_reports_the_shell_status(self):
        with timed("/bin/bash", "-c", "kill -TERM $$") as command:
            self.assertEqual(command.wait(timeout=10), 143)

    def test_terminal_hangup_stops_the_separate_session(self):
        with timed("/bin/bash", "-c", "echo $$; exec sleep 20") as command:
            self.assertTrue(select.select([command.stdout], [], [], 5)[0])
            leader = int(command.stdout.readline())
            command.send_signal(signal.SIGHUP)
            self.assertEqual(command.wait(timeout=10), 129)
            with self.assertRaises(ProcessLookupError):
                os.kill(leader, 0)

    def test_timeout_allows_cleanup_without_converting_it_to_success(self):
        with timed(
            "/bin/bash", "-c", 'trap "echo stopped; exit 0" TERM; sleep 20', seconds=1
        ) as command:
            output, error = command.communicate(timeout=15)
            self.assertEqual(command.returncode, 124, error)
            self.assertEqual(output.strip(), "stopped")
            self.assertIn("test command exceeded 1", error)

    def test_writer_cannot_outlive_a_leader_that_obeys_term(self):
        # The writer inherits ignored TERM. Its parent restores the default.
        script = "trap '' TERM; sleep 5 >/dev/null 2>&1 & trap - TERM; echo $!; wait"
        with self.assertRaises(subprocess.TimeoutExpired):
            with process_group.child(
                ["/bin/bash", "-c", script], stdout=subprocess.PIPE, grace=0.1
            ) as leader:
                with leader.stdout as output:
                    writer = int(output.readline())
                leader.wait(timeout=0.1)
        with self.assertRaises(ProcessLookupError):
            os.kill(writer, 0)

    def test_unconfirmed_shutdown_overrides_success(self):
        errors = io.StringIO()
        with patch("os.killpg", side_effect=PermissionError), redirect_stderr(errors):
            with self.assertRaises(process_group.UnconfirmedStop) as failure:
                process_group.run(["/usr/bin/true"])
        self.assertEqual(failure.exception.code, 1)
        self.assertIn("could not confirm", errors.getvalue())

    def test_interrupt_during_timeout_reaches_the_group_and_wins(self):
        # Report readiness from the TERM handler. Sending INT any earlier
        # exercises ordinary cancellation instead of the cleanup race.
        script = dedent("""
            import signal
            signal.alarm(20)
            signal.signal(signal.SIGTERM, lambda *_: print("stopping", flush=True))
            try:
                while True:
                    signal.pause()
            except KeyboardInterrupt:
                print("interrupted")
        """)
        with timed(sys.executable, "-S", "-c", script, seconds=1) as command:
            self.assertTrue(select.select([command.stdout], [], [], 5)[0])
            self.assertEqual(command.stdout.readline().strip(), "stopping")
            command.send_signal(signal.SIGINT)
            output, error = command.communicate(timeout=15)
            self.assertEqual(command.returncode, 130, error)
            self.assertEqual(output.strip(), "interrupted")
