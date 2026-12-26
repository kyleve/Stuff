"""GitHub JSON transport. Never forward credentials through a redirect."""

from http.client import HTTPException
import json
import os
from urllib.error import HTTPError
from urllib.request import HTTPRedirectHandler, Request, build_opener


# This is GitHub's REST contract version, not the current date. Keep the pin
# until we review the next version's breaking changes. Supported versions:
# https://docs.github.com/en/rest/about-the-rest-api/api-versions
API_VERSION = "2022-11-28"


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(request, allow_missing=False):
    try:
        with build_opener(NoRedirects).open(request, timeout=120) as response:
            if response.status == 204:
                return {}
            result = json.load(response)
    except HTTPError as error:
        error.close()
        if allow_missing and error.code == 404:
            return None
        # Response bodies and headers can contain credentials or private data.
        raise ValueError(f"{request.host}: HTTP {error.code}") from error
    except (HTTPException, OSError, ValueError) as error:
        # Header validation can echo the bearer token. A malformed status line
        # can also include private response data. Expose only the error category.
        raise ValueError(
            f"{request.host}: GitHub request failed ({type(error).__name__})"
        ) from None
    if result is None:
        # Only a real 404 above can establish that a resource is absent.
        raise ValueError(f"{request.host}: unexpected JSON null")
    return result


def _fetch(path, headers):
    return request_json(
        Request(
            f"https://api.github.com/{path}",
            headers={
                "Accept": "application/vnd.github+json",
                "X-GitHub-Api-Version": API_VERSION,
                **headers,
            },
        )
    )


def public_github_fetch(path: str):
    """Never send credentials on the signing worker's public repository reads."""
    return _fetch(path, {})


def github_fetch(path: str):
    token = os.environ.get("GH_TOKEN", "")
    if not token:
        raise ValueError("GH_TOKEN is required to check the current branch and label")
    return _fetch(path, {"Authorization": f"Bearer {token}"})
