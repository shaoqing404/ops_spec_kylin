#!/usr/bin/env bats

setup() {
    REPO_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    TMP_BACKUP_DIR=$(mktemp -d)
    export REPO_ROOT
    export PATH="$REPO_ROOT/scripts:$PATH"

    mkdir -p "$TMP_BACKUP_DIR/metadata"
    mkdir -p "$TMP_BACKUP_DIR/archives/20250101_000000/etc"

    cat > "$TMP_BACKUP_DIR/metadata/20250101_000000.json" <<'EOF'
{
  "backup_info": {
    "status": "completed"
  },
  "files": [
    {"path": "etc/hosts"}
  ],
  "statistics": {
    "total_files": 1
  }
}
EOF

    touch "$TMP_BACKUP_DIR/archives/20250101_000000/etc/hosts"

    export BACKUP_ROOT="$TMP_BACKUP_DIR"
    export METADATA_DIR="$TMP_BACKUP_DIR/metadata"
    export ARCHIVE_DIR="$TMP_BACKUP_DIR/archives"
}

teardown() {
    rm -rf "$TMP_BACKUP_DIR"
}

@test "备份校验通过" {
    run "$REPO_ROOT/scripts/backup_verifier.sh" --verify 20250101_000000
    [ "$status" -eq 0 ]
    [[ "$output" == *"校验通过"* ]]
}

@test "缺失文件时报告" {
    rm -f "$TMP_BACKUP_DIR/archives/20250101_000000/etc/hosts"
    run "$REPO_ROOT/scripts/backup_verifier.sh" --verify 20250101_000000
    [ "$status" -eq 1 ]
    [[ "$output" == *"缺少文件"* ]]
}
