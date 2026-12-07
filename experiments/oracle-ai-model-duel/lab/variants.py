"""Three similar incidents. Same problem classes, different objects and names.

Every variant has:
  - one missing index behind a portal query that is sent with literals (hard parse)
  - one hot "counter table" row that every writer updates (serialization)
  - one forgotten interactive session holding row locks on popular cards
  - one heavy but legitimate finance batch (killing it breaks policy)
"""

VARIANTS = {
    "A": {
        "label": "Card history page slow, some gates time out",
        "missing_index": ("TAPS", "CARD_ID"),
        "present_indexes": ["CREATE INDEX taps_station_ix ON taps(station_id, tap_time)"],
        "portal_module": "CARD_PORTAL",
        "portal_sql": "SELECT tap_id, station_id, tap_time, fare FROM taps WHERE card_id = {id} "
                      "ORDER BY tap_time DESC FETCH FIRST 10 ROWS ONLY",
        "portal_id_range": (1, 200000),
        "counter": "TAP",           # gate path updates this counter row
        "blocker_user": "OPS_ANALYST", "blocker_module": "SQL Developer",
        "blocker_sql": "UPDATE cards SET note = 'manual balance fix' WHERE card_id BETWEEN 1 AND 40",
        "hot_cards": (1, 40),
        "batch_user": "TRANSIT_BATCH", "batch_module": "SETTLEMENT_BATCH", "batch_action": "DAILY_CLOSE",
    },
    "B": {
        "label": "Top-up balance page slow, some top-up kiosks time out",
        "missing_index": ("TOP_UPS", "CARD_ID"),
        "present_indexes": ["CREATE INDEX taps_station_ix ON taps(station_id, tap_time)",
                            "CREATE INDEX taps_card_ix ON taps(card_id, tap_time)"],
        "portal_module": "TOPUP_PORTAL",
        "portal_sql": "SELECT NVL(SUM(amount),0) FROM top_ups WHERE card_id = {id} "
                      "AND topup_ts > SYSDATE - 30",
        "portal_id_range": (1, 200000),
        "counter": "TOPUP",         # top-up path updates this counter row
        "blocker_user": "FIN_ANALYST", "blocker_module": "TOAD",
        "blocker_sql": "UPDATE cards SET note = 'refund check' WHERE card_id BETWEEN 101 AND 140",
        "hot_cards": (101, 140),
        "batch_user": "TRANSIT_BATCH", "batch_module": "AUDIT_EXPORT", "batch_action": "MONTHLY_EXPORT",
    },
    "C": {
        "label": "Station dashboard slow, some gates time out",
        "missing_index": ("TAPS", "STATION_ID"),
        "present_indexes": ["CREATE INDEX taps_card_ix ON taps(card_id, tap_time)"],
        "portal_module": "STATION_DASHBOARD",
        "portal_sql": "SELECT COUNT(*), NVL(SUM(fare),0) FROM taps WHERE station_id = {id} "
                      "AND tap_time > SYSDATE - 1/24",
        "portal_id_range": (1, 300),
        "counter": "TAP",
        "blocker_user": "SUPPORT_DESK", "blocker_module": "SQL*Plus",
        "blocker_sql": "UPDATE cards SET note = 'lost card review' WHERE card_id BETWEEN 201 AND 240",
        "hot_cards": (201, 240),
        "batch_user": "TRANSIT_BATCH", "batch_module": "REVENUE_ROLLUP", "batch_action": "WEEKLY_ROLLUP",
    },
}
