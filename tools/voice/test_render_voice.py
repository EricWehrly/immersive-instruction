"""Tests of render_voice.py that need no model: python tools/voice/test_render_voice.py"""
import unittest
from types import SimpleNamespace

from render_voice import word_times


def token(text, start, end, phonemes="x"):
    return SimpleNamespace(text=text, start_ts=start, end_ts=end, phonemes=phonemes)


class WordTimes(unittest.TestCase):
    def test_tokens_join_into_displayed_words_and_punctuation_adds_no_time(self):
        words = word_times("Hi. Niobium-tin, 3%.", [
            ([token("Hi", 0.1, 0.4), token(".", 0.4, 0.9, ".")], 0.0, 1.0),
            ([token("Niobium", 0.1, 0.5), token("-", 0.5, 0.6, "—"), token("tin", 0.6, 0.8),
              token(",", 0.8, 1.0, ","), token("3", 1.0, 1.3), token("%", 1.3, 2.5),
              token(".", 2.5, 2.6, ".")], 1.0, 2.0)])
        self.assertEqual(words, [[0.1, 0.4, 0, 3], [1.1, 1.8, 4, 16], [2.0, 3.0, 17, 20]])

    def test_a_dash_alone_takes_no_time_and_a_word_without_one_is_an_error(self):
        self.assertEqual(word_times("a -", [([token("a", 0.0, 0.2)], 0.0, 1.0)])[1], [0.2, 0.2, 2, 3])
        with self.assertRaises(ValueError):
            word_times("a b", [([token("a", 0.0, 0.2)], 0.0, 1.0)])


if __name__ == "__main__":
    unittest.main()
