import unittest

from check_version import parse, release


class CheckVersionTest(unittest.TestCase):
    def test_takes_name_and_build_number_from_the_tag(self):
        self.assertEqual(parse("v0.1.0-beta.1"), ("0.1.0-beta.1", 10001))
        self.assertEqual(parse("v0.1.0"), ("0.1.0", 10099))
        self.assertEqual(parse("v12.34.56-beta.7"), ("12.34.56-beta.7", 12345607))

    def test_build_numbers_rise_with_the_version(self):
        tags = ["v0.0.1-beta.1", "v0.1.0-beta.1", "v0.1.0-beta.2", "v0.1.0", "v0.1.1-beta.1", "v1.0.0"]
        numbers = [parse(tag)[1] for tag in tags]
        self.assertEqual(numbers, sorted(set(numbers)))

    def test_refuses_other_tags(self):
        for tag in ["0.1.0", "v0.1", "v0.100.0", "v0.1.100", "v01.0.0", "v0.1.0-rc.1",
                    "v0.1.0-beta", "v0.1.0-beta.0", "v0.1.0-beta.99", "v2001.0.0", "v0.1.0\n"]:
            with self.subTest(tag=tag):
                self.assertIsNone(parse(tag))
                with self.assertRaises(ValueError):
                    release(tag, [])

    def test_requires_a_higher_version_than_every_other_tag(self):
        self.assertEqual(release("v0.2.0", ["v0.1.0", "v0.2.0", "not-a-release"])[1], 20099)
        for earlier in ["v0.2.0", "v0.3.0-beta.1"]:
            with self.subTest(earlier=earlier), self.assertRaises(ValueError):
                release("v0.1.9", [earlier])


if __name__ == "__main__":
    unittest.main()
