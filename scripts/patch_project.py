import hashlib

import engine


def inputs(original):
    return {p.relative_to(original).as_posix(): p.read_bytes()
            for p in original.rglob("*") if p.is_file()}


def record(root, lock, name, script, resolved, output):
    path = root / "patches" / (name + ".sed")
    if not script:
        path.unlink()
        for key in ("patches", "resolved_patches"):
            del lock[key][name]
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(script)
        lock["patches"][name] = hashlib.sha256(script).hexdigest()
        lock["resolved_patches"][name] = hashlib.sha256(resolved).hexdigest()
    lock["outputs"][name] = hashlib.sha256(output).hexdigest()


def replay(root, lock, archive, base):
    output = engine.materialize(root, lock, base, archive.parent)
    return base / "source", output
