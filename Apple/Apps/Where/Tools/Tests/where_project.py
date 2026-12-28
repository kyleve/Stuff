"""Tuist wire examples for the Where commands that read the application project."""


def project():
    configurations = []
    schemes = []
    target = {"targetName": "Where"}
    for name, scheme, bundle, icon in (
        ("Debug", "Dev Scheme", "com.example.debug", "AppIconDev"),
        ("Beta", "Test Scheme", "com.example.staging", "AppIconBeta"),
        ("Release", "Store Scheme", "com.example.public", "AppIconStore"),
    ):
        settings = {
            "PRODUCT_BUNDLE_IDENTIFIER": bundle,
            "WHERE_PRIMARY_APP_ICON_NAME": icon,
            "ASSETCATALOG_COMPILER_APPICON_NAME": icon,
        }
        key = {"rawValue": name}
        configurations.append(
            {
                "name": key,
                "settings": {k: {"string": {"_0": v}} for k, v in settings.items()},
            }
        )
        schemes.append(
            {
                "name": scheme,
                "shared": True,
                "hidden": False,
                "buildAction": {"targets": [target]},
                "runAction": {
                    "configuration": key,
                    "executable": {"executable": {"_0": target}},
                },
            }
        )
    schemes.append(dict(schemes[0], name="Where", hidden=True))
    return {
        "targets": [
            {
                "name": "Where",
                "product": "app",
                "settings": {"configurations": configurations},
            }
        ],
        "schemes": schemes,
    }
