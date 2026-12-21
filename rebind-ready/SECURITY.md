# Security Policy

## Supported versions

Security fixes are best effort, with no guarantee. Only the latest release is considered, and only
inside its support period, after which nothing is expected (see [`SUPPORT.md`](SUPPORT.md)).

| Version line | Best-effort fixes until |
|---|---|
| 1.x | 2027-11-23 |

## What to report

Rebind Ready is GDScript, a demo scene and tests that run in Godot. Report problems such as:

- A bindings file that makes the addon run code, or read or write a file that is not its own.
- A script or test that reads, writes or sends files or data it should not.
- Personal data (names, paths, emails, keys) in the repository.

## How to report

Please don't open a public issue for this. Use the repository's private vulnerability report
form: <https://github.com/revenantworks/godot-addons/security/advisories/new>.

Include what you found, where it is (file and line), and steps to reproduce it. Use placeholders
instead of real secrets or other people's data.

## What to expect

We read reports when time allows. A reply isn't guaranteed, and neither is a fix or a fix date.
The addon comes "AS IS", with no paid support.

Disclosure is coordinated: please keep a report private until a fix is released or 90 days have
passed, whichever comes first. Reporters are credited in the release notes unless they ask not to be.
