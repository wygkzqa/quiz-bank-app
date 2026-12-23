"""从各科最新的版本文件生成 catalog.json。发布后保留旧版文件。"""
import hashlib
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parent
latest = {}


def unique_ids(items):
    ids = {item["id"] for item in items}
    if not all(isinstance(i, str) and i.strip() for i in ids) or len(ids) != len(items):
        raise ValueError("ID 为空或重复")
    return ids


def validate(bank):
    if bank["schemaVersion"] != 1 or not bank["title"].strip() or not bank["questions"]:
        raise ValueError("检查格式版本、科目名称和题目列表")
    passages = unique_ids(bank["passages"])
    for passage in bank["passages"]:
        if not passage["text"].strip():
            raise ValueError("阅读原文为空")
    questions = unique_ids(bank["questions"])
    unique_ids(bank["collections"])
    for group in bank["collections"]:
        ids = group["questionIds"]
        if not ids or len(set(ids)) != len(ids) or not set(ids) <= questions:
            raise ValueError(f"{group['id']} 的题目索引无效")
    for q in bank["questions"]:
        valid = q["revision"] >= 1 and q["prompt"].strip() and q["topic"].strip()
        if "passageId" in q and q["passageId"] not in passages:
            raise ValueError(f"{q['id']} 缺少阅读原文")
        if q["kind"] == "choice":
            ids = unique_ids(q["options"])
            texts = {o["text"].strip() for o in q["options"]}
            valid = valid and len(ids) >= 2 and "" not in texts and len(texts) == len(ids) and q["answerId"] in ids
        elif q["kind"] == "judge":
            valid = valid and isinstance(q["answer"], bool)
        elif q["kind"] == "selfCheck":
            valid = valid and q["reference"].strip()
        else:
            raise ValueError(f"{q['id']} 的题型不支持")
        if not valid:
            raise ValueError(f"{q['id']} 的题干、版本或答案无效")


for path in sorted((root / "banks").glob("*.json")):
    match = re.fullmatch(r"([a-z0-9-]+)-v([1-9]\d*)\.json", path.name)
    if not match:
        raise ValueError(f"{path.name} 应使用 科目ID-v版本号.json 格式")
    subject, version = match[1], int(match[2])
    if subject not in latest or version > latest[subject][0]:
        latest[subject] = (version, path)

if not latest:
    raise ValueError("未找到任何科目文件")
subjects = []
for subject, (version, path) in latest.items():
    data = path.read_bytes()
    bank = json.loads(data)
    if bank["id"] != subject or bank["version"] != version:
        raise ValueError(f"{path.name} 与内部 ID 或版本号不符")
    validate(bank)
    subjects.append(dict(id=subject, title=bank["title"], version=version,
                         path=path.relative_to(root).as_posix(), count=len(bank["questions"]),
                         sha256=hashlib.sha256(data).hexdigest()))
    print(bank["title"], f"v{version}", len(bank["questions"]), "题")

catalog = {"schemaVersion": 1, "subjects": subjects}
(root / "catalog.json").write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
