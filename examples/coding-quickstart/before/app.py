def process(records):
    out = []
    for r in records:
        if r["status"] == "active":
            for field in r["fields"]:
                if field["type"] == "score":
                    if field["value"] > 0:
                        if field["value"] < 100:
                            out.append({
                                "id": r["id"],
                                "score": field["value"]
                            })
    return out
