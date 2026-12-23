#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
sqlite3 build/example.sqlite <<'SQL'
DROP TABLE IF EXISTS message;
DROP TABLE IF EXISTS handle;
DROP TABLE IF EXISTS chat_message_join;
DROP TABLE IF EXISTS chat;
CREATE TABLE message(handle_id INTEGER,text TEXT,is_from_me INTEGER,service TEXT);
CREATE TABLE handle(id TEXT);
CREATE TABLE chat_message_join(message_id INTEGER,chat_id INTEGER);
CREATE TABLE chat(style INTEGER);
INSERT INTO handle VALUES ('test@example.invalid');
INSERT INTO message VALUES (1,'bonjour',0,'iMessage'),(1,'sms',0,'SMS'),(1,'groupe',0,'iMessage');
INSERT INTO chat VALUES (43);
INSERT INTO chat_message_join VALUES(3,1);
SQL
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -c Sources/PTY.c -o build/pty.o
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -O2 -c Sources/Meter.c -o build/meter.o
swiftc -import-objc-header Sources/Bridge.h build/meter.o build/pty.o -D DEBUG -target arm64-apple-macosx14.0 -module-cache-path build/cache Sources/*.swift -o build/layout
build/layout --smoke
for i in {0..12}; do test -s "build/view-$i.png"; done
sips -s format jpeg build/view-0.png --out build/check.jpg >/dev/null
sips -s format pdf build/view-0.png --out build/check.pdf >/dev/null
printf '{\\rtf1\\ansi Titt}' > build/check.rtf
textutil -convert txt -output build/check.txt build/check.rtf
grep -q Titt build/check.txt
test -s build/check.jpg && test -s build/check.pdf
echo "JPEG PDF TXT OK"
for i in {0..15}; do test -s "build/settings-$i.png"; done
ditto -c -k --keepParent build/check.txt build/check.zip
unzip -tq build/check.zip
for name in compact shelf widgets drop-zones music-{expanded,playing,queue,library,lyrics} minimum-{2,3,4,5,12}; do test -s "build/$name.png"; done
echo "Panneaux, préférences et ZIP OK"
