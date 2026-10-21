#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
idea_home="${IDEA_HOME:-}"
explicit_idea_path=false
for argument in "$@"; do
    case "$argument" in
        -PideaPath=*)
            idea_home="${argument#-PideaPath=}"
            explicit_idea_path=true
            ;;
    esac
done
if [[ "$explicit_idea_path" == false && -z "$idea_home" && -d "/Applications/IntelliJ IDEA.app" ]]; then
    idea_home="/Applications/IntelliJ IDEA.app"
fi
if [[ -n "$idea_home" ]]; then
    runtime_home=""
    for candidate in "$idea_home/Contents/jbr/Contents/Home" "$idea_home/jbr" "$idea_home/jbr/Contents/Home"; do
        if [[ -x "$candidate/bin/java" ]]; then
            runtime_home="$candidate"
            break
        fi
    done
    if [[ -z "$runtime_home" ]]; then
        echo "The selected IDEA SDK must include its Java 25 runtime." >&2
        exit 1
    fi
    export JAVA_HOME="$runtime_home"
fi
if [[ -z "${JAVA_HOME:-}" || ! -x "$JAVA_HOME/bin/java" ]]; then
    echo "Set JAVA_HOME to Java 25 when building with the official downloaded SDK." >&2
    exit 1
fi
java_version="$("$JAVA_HOME/bin/java" -XshowSettings:properties -version 2>&1 | awk '$1 == "java.specification.version" { print $3 }')"
if [[ "$java_version" != 25 ]]; then
    echo "The plugin build requires Java 25 (found $java_version)." >&2
    exit 1
fi
exec "$repo_root/plugins/intellij/gradlew" -p "$repo_root/plugins/intellij" \
    "-PideaPath=$idea_home" test buildPlugin verifyPluginStructure --no-daemon "$@"
