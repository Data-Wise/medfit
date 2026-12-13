import unittest

from harness_receipts import validate

SHA = "a" * 40


def sample(kind):
    family = "sonnet" if kind == "code" else "opus"
    return {
        "id": kind,
        "scope": kind,
        "subject": SHA,
        "requested": family,
        "effective": "claude-" + family + "-5-5",
        "effort": "high",
        "outcome": "pass",
        "reviewer": "independent",
        "implementer": "author",
    }


class Routes(unittest.TestCase):
    def test_scope(self):
        for needs in (["code"], ["architecture"], ["code", "architecture"]):
            records = {k: sample(k) for k in needs}
            validate(SHA, needs, records, records)
            with self.assertRaises(ValueError):
                validate(SHA, needs, {}, records)

    def test_incomplete(self):
        p = {"code": sample("code")}
        for key, value in [
            ("outcome", "unavailable"),
            ("effective", "claude-opus-5-5"),
            ("reviewer", "author"),
            ("effort", "medium"),
            ("subject", "b" * 40),
        ]:
            r = {"code": {**p["code"], key: value}}
            for provider in (r, p):
                with self.assertRaises(ValueError):
                    validate(SHA, ["code"], r, provider)

    def test_proof(self):
        p = {"proof": sample("proof")}
        with self.assertRaises(KeyError):
            validate(SHA, ["proof"], p, p)
        p["proof"].update(skill="math-proof:solo", evidence="invocation-1")
        validate(SHA, ["proof"], p, p)


if __name__ == "__main__":
    unittest.main()
