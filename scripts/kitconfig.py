#!/usr/bin/env python3
"""Read the kit's model config (kit.config.json + optional kit.config.local.json).
Usage: kitconfig.py model <agent>   -> prints provider/model#variant
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))


def models():
    out = {}
    for name in ("kit.config.json", "kit.config.local.json"):
        p = os.path.join(ROOT, name)
        if os.path.exists(p):
            out.update(json.load(open(p)).get("models", {}))
    return out


def split(spec):
    """'provider/model#variant' -> (provider, model, variant or None)"""
    base, _, variant = spec.partition("#")
    provider, _, model = base.partition("/")
    if not provider or not model:
        raise ValueError("bad model spec: %r (want provider/model#variant)" % spec)
    return provider, model, (variant or None)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "model":
        print(models()[sys.argv[2]])
    else:
        sys.exit(__doc__)
