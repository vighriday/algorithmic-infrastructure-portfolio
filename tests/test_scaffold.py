"""Scaffold health checks — verifies the package layout resolves correctly.

Replaced with domain-specific suites once application code lands in `src/`.
"""

from __future__ import annotations

import importlib
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKAGES = ["src", "src.api", "src.core_ml", "src.data_pipelines"]


@pytest.mark.unit
@pytest.mark.parametrize("module_name", PACKAGES)
def test_packages_importable(module_name: str) -> None:
    module = importlib.import_module(module_name)
    assert module is not None


@pytest.mark.unit
def test_version_exposed() -> None:
    import src

    assert isinstance(src.__version__, str)
    assert src.__version__.count(".") >= 1


@pytest.mark.unit
@pytest.mark.parametrize(
    "artifact",
    [
        "README.md",
        "LICENSE",
        "docker-compose.yml",
        "pyproject.toml",
        "pytest.ini",
        "requirements.txt",
        ".github/workflows/ci.yml",
        "infrastructure/azure/main.bicep",
    ],
)
def test_required_artifacts_present(artifact: str) -> None:
    assert (REPO_ROOT / artifact).is_file(), f"missing artifact: {artifact}"
