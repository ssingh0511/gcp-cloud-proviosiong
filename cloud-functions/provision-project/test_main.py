import pytest

from main import ValidationError, validate_request


def test_valid_request_produces_project_id():
    payload = {
        "requester": "jane.doe@deakin.edu.au",
        "unit_type": "student",
        "unit_name": "Jane Doe",
        "monthly_budget_amount": 20,
    }
    result = validate_request(payload)
    assert result["project_id"].startswith("student-jane-doe-")
    assert result["monthly_budget_amount"] == 20


def test_missing_field_raises():
    payload = {"requester": "a@b.com", "unit_type": "student"}
    with pytest.raises(ValidationError):
        validate_request(payload)


def test_invalid_unit_type_raises():
    payload = {
        "requester": "a@b.com",
        "unit_type": "guest",
        "unit_name": "test",
        "monthly_budget_amount": 10,
    }
    with pytest.raises(ValidationError):
        validate_request(payload)


def test_budget_over_cap_raises():
    payload = {
        "requester": "a@b.com",
        "unit_type": "course",
        "unit_name": "cs101",
        "monthly_budget_amount": 1000,
    }
    with pytest.raises(ValidationError):
        validate_request(payload)


def test_negative_budget_raises():
    payload = {
        "requester": "a@b.com",
        "unit_type": "course",
        "unit_name": "cs101",
        "monthly_budget_amount": -5,
    }
    with pytest.raises(ValidationError):
        validate_request(payload)
