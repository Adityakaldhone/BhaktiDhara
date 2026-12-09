from datetime import datetime, timedelta, timezone

from app.cron import (
    GANESHA_DEITY_KEY,
    GANESHA_TUESDAY_MESSAGES,
    ganesha_tuesday_due,
)


def test_ganesha_push_is_only_due_on_8_dec_2026():
    ist = timezone(timedelta(hours=5, minutes=30))
    assert ganesha_tuesday_due(datetime(2026, 12, 8, 7, 0, tzinfo=ist))
    assert not ganesha_tuesday_due(datetime(2026, 12, 7, 23, 0, tzinfo=ist))
    assert not ganesha_tuesday_due(datetime(2026, 12, 9, 7, 0, tzinfo=ist))


def test_ganesha_push_has_three_languages_and_opens_ganesh():
    locales = [message["locale"] for message in GANESHA_TUESDAY_MESSAGES]
    assert locales == ["mr", "hi", "en"]
    titles = {message["locale"]: message["title"] for message in GANESHA_TUESDAY_MESSAGES}
    assert "मंगळवार" in titles["mr"]
    assert "मंगलवार" in titles["hi"]
    assert "Tuesday" in titles["en"]
    assert len({message["body"] for message in GANESHA_TUESDAY_MESSAGES}) == 3
    assert GANESHA_DEITY_KEY == "Lord Ganesha"
