import os
import re
import subprocess
import sys

TAG = re.compile(r"v(0|[1-9]\d*)\.(0|[1-9]\d?)\.(0|[1-9]\d?)(?:-beta\.([1-9]\d?))?\Z")
FINAL = 99


def parse(tag):
    match = TAG.match(tag)
    if not match:
        return None
    major, minor, patch = (int(part) for part in match.group(1, 2, 3))
    beta = int(match.group(4)) if match.group(4) else FINAL
    if major > 2000 or (match.group(4) and beta >= FINAL):
        return None
    return tag[1:], major * 1_000_000 + minor * 10_000 + patch * 100 + beta


def release(tag, tags):
    version = parse(tag)
    if version is None:
        raise ValueError(f"tag {tag} is not vX.Y.Z or vX.Y.Z-beta.N (Y, Z up to 99, N up to 98)")
    for other in tags:
        earlier = parse(other)
        if other != tag and earlier is not None and earlier[1] >= version[1]:
            raise ValueError(f"{tag} is not higher than the existing tag {other}")
    return version


def main():
    listed = subprocess.run(["git", "tag", "--list", "v*"], check=True, capture_output=True, text=True)
    try:
        name, build = release(sys.argv[1], listed.stdout.split())
    except ValueError as error:
        sys.exit(str(error))
    print(f"Releasing {name}, build {build}.")
    output = os.environ.get("GITHUB_OUTPUT")
    if output:
        with open(output, "a", encoding="utf-8") as file:
            file.write(f"name={name}\nbuild={build}\n")


if __name__ == "__main__":
    main()
