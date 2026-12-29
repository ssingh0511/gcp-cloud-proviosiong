from types import SimpleNamespace

from main import REQUIRED_LABELS, check_labels


def _fake_project(labels):
    return SimpleNamespace(labels=labels)


def test_check_labels_all_present_returns_no_violations():
    labels = {label: "x" for label in REQUIRED_LABELS}
    assert check_labels(_fake_project(labels)) == []


def test_check_labels_missing_one_returns_violation():
    labels = {label: "x" for label in REQUIRED_LABELS if label != "owner"}
    violations = check_labels(_fake_project(labels))
    assert len(violations) == 1
    assert "owner" in violations[0]


def test_check_labels_empty_returns_all_missing():
    violations = check_labels(_fake_project({}))
    assert len(violations) == len(REQUIRED_LABELS)
