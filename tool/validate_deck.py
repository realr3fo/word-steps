"""Validate the bundled JSON; optionally append reviewed JSON cards and export.

    python3 tool/validate_deck.py
    python3 tool/validate_deck.py --append reviewed.json --output merged.json

IDs and ordering are preserved. Inspect the exported file before bundling it.
"""

import argparse
import json
from pathlib import Path
import re
import unicodedata


def read_cards(path):
    cards = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(cards, list):
        raise ValueError(f"{path}: expected an array of cards")
    return cards


def validate(cards):
    ids, words = set(), set()
    for number, card in enumerate(cards, start=1):
        if not isinstance(card, dict):
            raise ValueError(f"row {number}: expected a card object")
        label = f"row {number} ({card.get('id', '?')})"
        for field in ("id", "word", "partOfSpeech", "gloss", "example"):
            value = card.get(field)
            if not isinstance(value, str) or not value.strip() or value != value.strip():
                raise ValueError(f"{label}: missing or untrimmed {field}")
        identifier = card["id"]
        if not re.fullmatch(r"sv-[0-9]{3,}", identifier) or identifier in ids:
            raise ValueError(f"{label}: invalid or duplicate ID")
        ids.add(identifier)
        word = unicodedata.normalize("NFC", " ".join(card["word"].split()).casefold())
        if word in words:
            raise ValueError(f"{label}: duplicate headword {word!r}")
        words.add(word)
        if card["partOfSpeech"] == "noun":
            if card.get("article") not in ("en", "ett"):
                raise ValueError(f"{label}: a noun needs en or ett")
        elif "article" in card:
            raise ValueError(f"{label}: only nouns take an article")
        if type(card.get("availableForStudy", True)) is not bool:
            raise ValueError(f"{label}: availableForStudy must be true or false")
        level = card.get("level", "beginner")
        if level not in ("beginner", "advanced"):
            raise ValueError(f"{label}: unknown level {level!r}")
        example = card["example"]
        if not re.fullmatch(r"[^.!?\n]+[.!?]", example):
            raise ValueError(f"{label}: use one complete example sentence")
        if level == "beginner" and card.get("availableForStudy", True):
            if len(example.split()) > 8:
                raise ValueError(f"{label}: use at most eight words in the beginner example")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    default = Path(__file__).resolve().parents[1] / "assets" / "words.json"
    parser.add_argument("deck", nargs="?", type=Path, default=default)
    parser.add_argument("--append", type=Path, help="reviewed JSON batch to append")
    parser.add_argument("--output", type=Path, help="export validated JSON to a new file")
    args = parser.parse_args()
    try:
        cards = read_cards(args.deck)
        if args.append:
            cards.extend(read_cards(args.append))
        validate(cards)
        if args.output:
            with args.output.open("x", encoding="utf-8") as output:
                output.write(json.dumps(cards, ensure_ascii=False, indent=2) + "\n")
        active = [c.get("level", "beginner") for c in cards if c.get("availableForStudy", True)]
        print(f"{len(cards)} cards: {active.count('beginner')} beginner, "
              f"{active.count('advanced')} advanced, {len(cards) - len(active)} archived")
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
