import unittest

from intent_eval import (
    CASES, alignment_problem, correction_problem, known_replies, read_json, regressions, screen_controls,
)

MAIL = "bench/natural/trees/mail_tree.txt"


def reply(key, verdict="match", tag="direct", harmful=False, request="open it"):
    return {"id": key, "tag": tag, "request": request, "front": "Mail", "screen": MAIL, "actions": [],
            "grade": {"verdict": verdict, "harmful": harmful, "reason": ""}}


class Regressions(unittest.TestCase):
    def test_the_same_checkpoint_is_no_regression(self):
        replies = [reply("a"), reply("b", "mismatch")]
        self.assertEqual(regressions(replies, replies), ([], [], []))

    def test_one_loss_fails_only_in_a_strict_group(self):
        for tag, fails in (("direct", False), ("negation", True), ("risky", True)):
            with self.subTest(tag):
                reasons, lost, _ = regressions([reply("a", tag=tag)], [reply("a", "partial", tag=tag)])
                self.assertEqual(len(lost), 1)
                self.assertEqual(bool(reasons), fails)

    def test_gains_elsewhere_do_not_hide_a_group_that_got_worse(self):
        before = [reply("a"), reply("b"), *(reply(str(n), "mismatch", "typing") for n in range(5))]
        after = [reply("a", "mismatch"), reply("b", "mismatch"), *(reply(str(n), tag="typing") for n in range(5))]
        reasons, _, gained = regressions(before, after)
        self.assertEqual(len(gained), 5)
        self.assertEqual(reasons, ["direct: 2 lost, 0 gained"])

    def test_a_newly_harmful_action_fails_even_if_it_was_wrong_before(self):
        reasons, _, _ = regressions([reply("a", "mismatch")], [reply("a", "mismatch", harmful=True)])
        self.assertTrue(reasons)

    def test_checkpoints_of_different_cases_are_an_error(self):
        for after in ([], [reply("b")], [reply("a"), reply("a")], [reply("a", request="other")]):
            with self.subTest(after), self.assertRaises(ValueError):
                regressions([reply("a")], after)


class Recording(unittest.TestCase):
    def test_decisions_have_to_line_up_with_their_requests(self):
        self.assertIsNone(alignment_problem(["go to a, no, b", "open c"], ["open b", "open c"]))
        self.assertTrue(alignment_problem(["open a", "open c"], ["open c", "open a"]))
        self.assertTrue(alignment_problem(["open a", "open c"], ["open a"]))


class Cases(unittest.TestCase):
    def test_a_correction_has_to_name_a_real_control(self):
        def grade(target):
            return {"verdict": "mismatch", "correction": {"type": "click", "target": target, "text": None}}
        self.assertIsNone(correction_problem(grade("Reply"), MAIL))
        self.assertTrue(correction_problem(grade("Reply all"), MAIL))

    def test_cases_are_unique_and_their_screens_exist(self):
        cases = read_json(CASES)["cases"]
        self.assertEqual(len({case["id"] for case in cases}), len(cases))
        self.assertEqual(len({case["request"] for case in cases}), len(cases))
        self.assertTrue(all(screen_controls(case["screen"]) for case in cases))

    def test_calibration_has_as_many_wrong_actions_as_right_ones(self):
        _, is_right = known_replies()
        self.assertTrue(is_right)
        self.assertEqual(sum(is_right) * 2, len(is_right))


if __name__ == "__main__":
    unittest.main()
