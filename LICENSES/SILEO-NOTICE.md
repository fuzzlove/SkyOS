# Sileo Notice

Upstream project: https://github.com/Sileo/Sileo

The upstream Sileo repository identifies itself as BSD-4-Clause licensed on GitHub. A copy of the BSD-4-Clause license text is included at `LICENSES/Sileo-LICENSE`.

SKYOS imports reflected metadata and permitted image resources from the official Sileo Debian package when `scripts/import_sileo_deb.sh` is run.

SKYOS does not bundle or execute the native Sileo Mach-O executable, dylibs, frameworks, or host install backend. The Sileo app card launches `SKYOSSileoRuntime`, a SKYOS-native frontend and package backend that installs only into the contained SKYOS Runtime.

The reflected Sileo resources must preserve upstream notices, license terms, and attribution before distribution.
