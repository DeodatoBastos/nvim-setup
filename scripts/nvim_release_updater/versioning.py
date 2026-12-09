from __future__ import annotations

from dataclasses import dataclass
import re

RELEASE_TAG_PATTERN = re.compile(r"^v(\d+)\.(\d+)\.(\d+)$")


@dataclass(frozen=True, order=True)
class SemanticReleaseTag:
    """Parsed stable Neovim release tag of the form `vMAJOR.MINOR.PATCH`."""

    major: int
    minor: int
    patch: int
    raw: str

    def __str__(self) -> str:
        return self.raw


def parse_release_tag(tag_text: str) -> SemanticReleaseTag:
    """Parse a strict `vMAJOR.MINOR.PATCH` release tag or raise `ValueError`.

    Example:
        `tag = parse_release_tag("v0.12.7")`
    """
    cleaned = tag_text.strip()
    match = RELEASE_TAG_PATTERN.match(cleaned)
    if not match:
        raise ValueError(
            f"Invalid Neovim release tag {tag_text!r}; expected format 'vMAJOR.MINOR.PATCH' (e.g. 'v0.12.7')."
        )
    major, minor, patch = (int(part) for part in match.groups())
    return SemanticReleaseTag(major=major, minor=minor, patch=patch, raw=cleaned)


def try_parse_release_tag(tag_text: str) -> SemanticReleaseTag | None:
    """Parse a `vMAJOR.MINOR.PATCH` tag, returning `None` for non-release tags.

    Example:
        `assert try_parse_release_tag("nightly") is None`
    """
    try:
        return parse_release_tag(tag_text)
    except ValueError:
        return None


def select_latest_release_tag(raw_tags: list[str]) -> SemanticReleaseTag:
    """Return the highest semantic `vMAJOR.MINOR.PATCH` tag from `raw_tags`.

    Example:
        `latest = select_latest_release_tag(["v0.12.6", "v0.12.7", "nightly"])`
    """
    parsed = [tag for text in raw_tags if (tag := try_parse_release_tag(text)) is not None]
    if not parsed:
        raise ValueError(
            f"No stable release tags found in {raw_tags!r}; expected at least one 'vMAJOR.MINOR.PATCH' tag."
        )
    return max(parsed)


def is_newer_release(
    current_tag: SemanticReleaseTag | None,
    latest_tag: SemanticReleaseTag,
) -> bool:
    """Return `True` when `latest_tag` is strictly newer than `current_tag`.

    Example:
        `is_newer_release(parse_release_tag("v0.12.6"), parse_release_tag("v0.12.7"))`
    """
    if current_tag is None:
        return True
    return (latest_tag.major, latest_tag.minor, latest_tag.patch) > (
        current_tag.major,
        current_tag.minor,
        current_tag.patch,
    )
