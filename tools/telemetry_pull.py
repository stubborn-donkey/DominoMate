#!/usr/bin/env python3
"""Firestore에 모인 플레이 기록(events)을 내 컴퓨터의 SQLite 데이터베이스로 내려받기.

쓰는 법 (자세한 건 firebase/README.md):
  pip install google-auth requests
  python tools/telemetry_pull.py --key 서비스계정키.json --db play.db

- 같은 기록은 두 번 안 들어감 (Firestore 문서 이름으로 구분). 여러 번 돌려도 새 기록만 더해짐.
- 표 events: 자주 쓰는 값은 칸으로, 전체 내용은 raw 칸에 JSON 그대로.
- Firestore 무료 한도: 하루 읽기 5만 건. 매번 처음부터 다 읽으니 기록이 5만 건을 넘으면 하루 한 번만 돌리기.
"""
import argparse
import json
import sqlite3
import sys

COLUMNS = [
    # 판별 집계와 이전 이벤트를 같은 DB에서 조회한다.
    ("schema", "INTEGER"), ("board_id", "TEXT"), ("run_id", "TEXT"),
    ("draws", "INTEGER"), ("hints", "INTEGER"), ("remaining", "INTEGER"), ("play_sec", "INTEGER"),
    ("first_push_sec", "INTEGER"), ("first_clear", "INTEGER"), ("challenge_star", "INTEGER"),
    ("name", "TEXT"), ("uid", "TEXT"), ("session", "INTEGER"), ("t", "TEXT"), ("ver", "TEXT"), ("os", "TEXT"),
    ("dev", "INTEGER"), ("mode", "TEXT"), ("level", "TEXT"), ("stage", "INTEGER"), ("lap", "INTEGER"),
    ("result", "TEXT"), ("alive", "INTEGER"), ("kills", "INTEGER"), ("enemies", "INTEGER"),
    ("try_sec", "INTEGER"), ("visit_sec", "INTEGER"), ("total_sec", "INTEGER"), ("run_sec", "INTEGER"),
    ("push_n", "INTEGER"), ("pushes", "INTEGER"), ("retries", "INTEGER"), ("tries", "INTEGER"), ("fails", "INTEGER"),
    ("visits", "INTEGER"), ("stars", "INTEGER"), ("par", "INTEGER"), ("used", "INTEGER"), ("placed", "INTEGER"),
    ("coins", "INTEGER"), ("coins_spent", "INTEGER"), ("hp", "INTEGER"), ("hp_loss", "INTEGER"),
    ("score", "INTEGER"), ("reason", "TEXT"), ("practice", "INTEGER"),
]


def from_value(v):
    """Firestore 값 형식({"integerValue": "3"} 등)을 보통 파이썬 값으로."""
    if "integerValue" in v:
        return int(v["integerValue"])
    if "doubleValue" in v:
        return float(v["doubleValue"])
    if "booleanValue" in v:
        return bool(v["booleanValue"])
    if "stringValue" in v:
        return v["stringValue"]
    if "arrayValue" in v:
        return [from_value(x) for x in v["arrayValue"].get("values", [])]
    if "mapValue" in v:
        return {k: from_value(x) for k, x in v["mapValue"].get("fields", {}).items()}
    return None


def doc_to_row(doc):
    data = {k: from_value(v) for k, v in doc.get("fields", {}).items()}
    row = {"doc": doc["name"], "raw": json.dumps(data, ensure_ascii=False)}
    for col, _ in COLUMNS:
        val = data.get(col)
        row[col] = int(val) if isinstance(val, bool) else (val if not isinstance(val, (list, dict)) else None)
    return row


def open_db(path):
    db = sqlite3.connect(path)
    cols = ", ".join(f"{c} {t}" for c, t in COLUMNS)
    db.execute(f"CREATE TABLE IF NOT EXISTS events (doc TEXT PRIMARY KEY, {cols}, raw TEXT)")
    existing = {row[1] for row in db.execute("PRAGMA table_info(events)")}
    for name, kind in COLUMNS:
        if name not in existing:
            db.execute(f"ALTER TABLE events ADD COLUMN {name} {kind}")
    return db


def save_rows(db, rows):
    names = ["doc"] + [c for c, _ in COLUMNS] + ["raw"]
    sql = f"INSERT OR IGNORE INTO events ({', '.join(names)}) VALUES ({', '.join('?' * len(names))})"
    before = db.total_changes
    db.executemany(sql, [[r[n] for n in names] for r in rows])
    db.commit()
    return db.total_changes - before


def fetch_docs(key_path):
    from google.oauth2 import service_account
    from google.auth.transport.requests import AuthorizedSession

    creds = service_account.Credentials.from_service_account_file(
        key_path, scopes=["https://www.googleapis.com/auth/datastore"])
    project = json.load(open(key_path, encoding="utf-8"))["project_id"]
    http = AuthorizedSession(creds)
    url = f"https://firestore.googleapis.com/v1/projects/{project}/databases/(default)/documents/events"
    token = None
    while True:
        params = {"pageSize": 300}
        if token:
            params["pageToken"] = token
        r = http.get(url, params=params, timeout=60)
        r.raise_for_status()
        body = r.json()
        yield from body.get("documents", [])
        token = body.get("nextPageToken")
        if not token:
            break


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--key", help="Firebase 서비스 계정 키(JSON) 파일")
    ap.add_argument("--db", default="play.db", help="저장할 SQLite 파일 (기본 play.db)")
    ap.add_argument("--from-jsonl", help="(시험용) Firestore 문서 JSON 한 줄씩 들어 있는 파일에서 읽기")
    a = ap.parse_args()
    db = open_db(a.db)
    if a.from_jsonl:
        docs = []
        for i, line in enumerate(open(a.from_jsonl, encoding="utf-8")):
            d = json.loads(line)
            if "fields" in d:
                d.setdefault("name", f"test/{i}")
                docs.append(d)
    elif a.key:
        docs = fetch_docs(a.key)
    else:
        sys.exit("--key 서비스계정키.json 을 주세요")
    rows = [doc_to_row(d) for d in docs]
    added = save_rows(db, rows)
    total = db.execute("SELECT COUNT(*) FROM events").fetchone()[0]
    print(f"읽은 기록 {len(rows)}개, 새로 넣은 기록 {added}개, 전체 {total}개 → {a.db}")


if __name__ == "__main__":
    main()
