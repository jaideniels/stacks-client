#!/usr/bin/env python3
"""Import flashcard decks from a CSV into the Stacks backend.

CSV columns: deck, then one column per fact (e.g. hangul,romanization,english).
The first fact column is used as the card name. Empty cells are left out of a
card's facts, but the first two fact columns are required. Cards are added in
file order, so put the cards you want learned first at the top of each deck.

Safe to re-run: existing stacks are matched by name and cards whose name is
already in the stack are skipped.

Usage:
    python3 tools/import_stacks.py content/hangul.csv --dry-run
    STACKS_TOKEN=... python3 tools/import_stacks.py content/hangul.csv
"""

import argparse
import csv
import json
import os
import sys
import urllib.request
from collections import OrderedDict

DEFAULT_BASE_URL = "https://stacks-tpzmh.ondigitalocean.app/v1/"
REQUIRED_FACTS = 2


class Api:
    def __init__(self, base_url, token):
        self.base_url = base_url.rstrip("/") + "/"
        self.token = token

    def request(self, method, path, body=None):
        data = json.dumps(body).encode("utf-8") if body is not None else None
        req = urllib.request.Request(self.base_url + path, data=data, method=method)
        # Matches the header the iOS app sends, leading space included.
        req.add_header("Authorization", " Bearer " + self.token)
        req.add_header("accept", "application/json")
        if data is not None:
            req.add_header("Content-Type", "application/json")
        with urllib.request.urlopen(req) as resp:
            return json.loads(resp.read().decode("utf-8"))

    def get_stacks(self):
        return self.request("GET", "stacks/")

    def create_stack(self, name):
        return self.request("POST", "stacks/", {"name": name})

    def add_card(self, stack_id, name, facts):
        body = {"name": name, "facts": [{"fact": f} for f in facts]}
        return self.request("POST", "stacks/%d/cards" % stack_id, body)


def load_decks(path):
    decks = OrderedDict()
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.reader(f)
        header = next(reader)
        if header[0] != "deck" or len(header) < 1 + REQUIRED_FACTS:
            sys.exit("Header must be 'deck' followed by at least %d fact columns" % REQUIRED_FACTS)
        for line_no, row in enumerate(reader, start=2):
            if not any(cell.strip() for cell in row):
                continue
            if len(row) != len(header):
                sys.exit("Line %d: expected %d columns, got %d" % (line_no, len(header), len(row)))
            cells = [cell.strip() for cell in row]
            deck, facts = cells[0], cells[1:]
            if not deck or not all(facts[:REQUIRED_FACTS]):
                sys.exit("Line %d: deck and the first %d fact columns are required"
                         % (line_no, REQUIRED_FACTS))
            decks.setdefault(deck, []).append([fact for fact in facts if fact])
    return decks


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("csv_path")
    parser.add_argument("--base-url", default=DEFAULT_BASE_URL)
    parser.add_argument("--dry-run", action="store_true",
                        help="validate and print the decks without calling the API")
    args = parser.parse_args()

    decks = load_decks(args.csv_path)

    if args.dry_run:
        for deck, cards in decks.items():
            print("%s (%d cards)" % (deck, len(cards)))
            for facts in cards:
                print("    " + " | ".join(facts))
        return

    token = os.environ.get("STACKS_TOKEN")
    if not token:
        sys.exit("Set STACKS_TOKEN to your API token")
    api = Api(args.base_url, token)

    existing = {s["name"]: s for s in api.get_stacks()}
    for deck, cards in decks.items():
        stack = existing.get(deck)
        if stack is None:
            stack = api.create_stack(deck)
            print("created stack %r (id %d)" % (deck, stack["id"]))
        else:
            print("found stack %r (id %d)" % (deck, stack["id"]))

        have = {c["name"] for c in stack.get("cards") or []}
        for facts in cards:
            if facts[0] in have:
                print("    skip %s (already there)" % facts[0])
                continue
            api.add_card(stack["id"], facts[0], facts)
            print("    added %s" % facts[0])


if __name__ == "__main__":
    main()
