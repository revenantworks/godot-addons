# Security Policy

## Supported versions

Security fixes are best effort, with no guarantee. Only the latest release of each addon is considered, and only
inside its support period, after which nothing is expected (see [`SUPPORT.md`](SUPPORT.md)).

| Addon | Version line | Best-effort fixes until |
|---|---|---|
| Rebind Ready | 1.x | 2027-11-23 |

## What to report

The addons here are GDScript, demo scenes, tools and tests that run in Godot and in
CI. Report problems such as:

- A script, tool or test that reads, writes, or sends files or data it should not.
- A saved file, such as a bindings file, that makes an addon run code, or read or write a file that
  is not its own.
- A workflow that leaks a token or lets a stranger run code in CI.
- Personal data (names, paths, emails, keys) in the repository or its history.

## How to report

Please don't open a public issue for this. Use the private form:
<https://github.com/revenantworks/godot-addons/security/advisories/new>.

Include the addon, what you found, where it is (file and line), and steps to reproduce it. Use
placeholders instead of real secrets or other people's data.

## What to expect

We read reports when time allows. A reply isn't guaranteed, and neither is a fix or a fix date.
These addons come "AS IS", with no paid support.

Disclosure is coordinated: please keep a report private until a fix is released or 90 days have passed,
whichever comes first. Reporters are credited in the release notes unless they ask not to be.
