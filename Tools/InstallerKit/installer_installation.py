"""Installation helpers for trusted commands that run before mise is installed."""

from Tools.InstallerKit.Catalog.src.installer_catalog.installation import (
    asset_url as asset_url,
    build_order as build_order,
    validate_native_build_id,
    validate_displayed_build as validate_displayed_build,
    validate_repository as validate_repository,
    site_url as site_url,
    manifest_path as manifest_path,
    manifest_url as manifest_url,
    install_url as install_url,
    validate_bundle_version as validate_bundle_version,
    validate_build_details as validate_build_details,
    validate_pull_request_title as validate_pull_request_title,
    validate_release as validate_release,
    validate_channel as validate_channel,
    manifest as manifest,
)


def build_id(run, attempt):
    if (
        not str(run).isdigit()
        or not str(attempt).isdigit()
        or int(run) < 1
        or int(attempt) < 1
    ):
        raise ValueError("A positive GitHub run ID and attempt are required")
    return validate_native_build_id({"run": int(run), "attempt": int(attempt)})
