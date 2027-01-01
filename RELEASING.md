# Releasing Zuber

Every push to `main` and every pull request targeting it runs the offline tests, builds the installable ZIP and runs a paid trip from the archive. The [workflow](https://github.com/itsspin/Zuber/actions/workflows/release.yml) keeps the ZIP as a build artifact. Only a newly pushed matching release tag publishes a build.

## One-time CurseForge setup

1. Zuber's CurseForge project ID is `1918205`. The [repository variable](https://github.com/itsspin/Zuber/settings/variables/actions) `CF_PROJECT_ID` should match that ID in the [CurseForge Authors dashboard](https://authors.curseforge.com/).
2. Generate an author upload token as described in the [CurseForge upload API documentation](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api). Store it in the [GitHub Actions secret](https://github.com/itsspin/Zuber/settings/secrets/actions/new) `CF_API_KEY`. Keep tokens out of files, chat, issues, and command history.
3. Run **Test and release Zuber** manually on **main** with **Check the CurseForge token** selected. This fetches game versions only. It confirms the API connection and version mapping. Project permissions and approval are checked by CurseForge when a real upload occurs.

If either setting is missing, the workflow publishes only to GitHub and records a warning. Do not enable a separate automatic packager for the same tags. GitHub Actions builds and uploads the ZIP directly.

CurseForge already received version 2.1.0 as file `10758107`. Do not resubmit it or reuse that version number. For new releases, tag a tested commit on `main`.

## Publish a version

1. Set the same new `major.minor.patch` version in `Zuber/Zuber.toc` and `Zuber/Core.lua`. Add Markdown release notes to `CurseForge/Changelog-2.1.1.md` for a patch such as 2.1.1, or `CurseForge/Changelog-2.2.md` for a minor version such as 2.2.0. Update the interface only after checking game compatibility.
2. Commit the change, push to **main**, and wait for the tests to pass. Verify the intended commit and check that the version has not already been uploaded.
3. Push a tag pointing at the approved commit. For example, after preparing version 2.1.1 on main, run the following commands.

```sh
git tag -a v2.1.1 -m "Zuber 2.1.1"
git push origin v2.1.1
```

GitHub rechecks the tagged code and ZIP, publishes a GitHub Release and submits the same archive to CurseForge as a release. The workflow looks up the exact Forever version indicated by the TOC, and stops if it cannot resolve one match. CurseForge handles approval. Check the returned file ID in the workflow log.

If the upload fails, check CurseForge for an existing file before retrying, especially after a timeout. If no file arrived, correct the repository settings and rerun the failed job. A retry checks the existing GitHub asset against the build before proceeding. Never move published tags.

## Local verification

The optional Windows application has its own build. Run `./Helper/build.ps1` and `python -B tests/helper32.py` on Windows. The separate helper ZIP should contain only `ZuberHelper.exe` and its guide. The game generates saved observations and the app generates the local data addon. Keep those out of all public packages. The existing release workflow publishes only the Zuber addon.

```sh
python -m pip install -r requirements-ci.txt
python -B tools/check.py
python -B tools/package.py
python -B tools/compat.py
python -B tests/release_test.py
python -I -S tools/release.py verify
```

The offline tests use simulated clients. Before releasing a networking change, check a real booking on both factions where possible, including cancellation, arrival, payment and reviews.
