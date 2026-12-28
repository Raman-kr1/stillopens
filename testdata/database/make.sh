#!/bin/sh
# Makes the test databases in this folder. Everything in them is made up.
#   docker run --rm --network none -v "$PWD/testdata/database:/w" -w /w stillopens-ref sh make.sh
# The image is Debian 13 with its sqlite3 package (SQLite 3.46.1). Another version can put things on
# other pages, and database_tests.blood names some pages by number.
set -eu
rm -f ./*.sqlite ./*.sqlite-wal

# A bit of everything: a table and an index of several pages, rows that go on in other pages, a
# table without row numbers and with rows around the longest that fit into a page, a view, a
# trigger, free pages.
sqlite3 plain.sqlite <<'SQL'
pragma page_size = 512;
pragma secure_delete = on;
create table person(id integer primary key, name text not null, age int, note text, picture blob);
create index person_name on person(name);
create view old as select * from person where age > 60;
create table place(code text primary key, city text) without rowid;
create trigger tidy after delete on person begin delete from place where code = old.name; end;
create table gone(a);
with recursive n(i) as (select 1 union all select i + 1 from n where i < 33)
  insert into person select i * 3, 'name ' || (i * 37 % 71), i * 7 % 90, substr('some words about this person', 1, i % 29), null from n;
insert into place select name, 'city ' || age from person where id < 30;
insert into place select printf('%0' || (id + 60) || 'd', id), 'x' from person where id < 60;
update person set picture = zeroblob(1300) where id = 30;
insert into gone values (zeroblob(1500));
drop table gone;
delete from person where id between 50 and 59;
update person set note = 'som' where id = 12;
SQL

# The list of tables fits into any page but the first, which has less room than the others.
sqlite3 branch.sqlite "pragma page_size = 512;
  create table a(x default '$(printf %0180d 0)'); create table b(x default '$(printf %0180d 0)');"

# 32 bytes at the end of each page are kept for an extension, the most that is possible here.
sqlite3 reserved.sqlite <<'SQL'
.filectrl reserve_bytes 32
pragma page_size = 512;
create table t(a integer primary key, b);
create index tb on t(b);
with recursive n(i) as (select 1 union all select i + 1 from n where i < 60) insert into t select i, 'text ' || (i * 7919) from n;
SQL

for encoding in le be; do
sqlite3 utf16$encoding.sqlite <<SQL
pragma page_size = 512;
pragma encoding = 'UTF-16$encoding';
create table t(a, b);
create index ta on t(a);
create table w(a primary key) without rowid;
create view v as select 1;
insert into t values ('one', 'Grüße'), ('two', zeroblob(600));
insert into w values ('three');
SQL
done

# Maps that say who uses each page, free pages, and rows that go on in other pages.
sqlite3 mapped.sqlite <<'SQL'
pragma page_size = 512;
pragma auto_vacuum = incremental;
create table t(a integer primary key, b);
create index tb on t(b);
with recursive n(i) as (select 1 union all select i + 1 from n where i < 40) insert into t select i, 'some text ' || (i * 7919) from n;
insert into t values (50, zeroblob(1200)), (51, zeroblob(1700));
delete from t where a = 50;
SQL

# A row with so many columns that the list of their types goes on in other pages.
{ echo 'pragma page_size = 512; create table t(c0'; seq 1 699 | sed 's/^/,c/'; echo '); insert into t values (0'; seq 1 699 | sed 's/^/,/'; echo ');'; } | sqlite3 columns.sqlite

# Names so long that the number of the first page is not on the page with the list of tables.
sqlite3 longname.sqlite "pragma page_size = 512;
  create table t$(printf %0300d 0)(a); create index i$(printf %0300d 0) on t$(printf %0300d 0)(a);"

# The format that SQLite wrote until 2012, and tables that have no pages of their own.
sqlite3 old.sqlite <<'SQL'
.dbconfig legacy_file_format on
pragma page_size = 512;
create virtual table box using rtree(id, x0, x1);
insert into box values (1, 0, 1), (2, 5, 9);
create view v as select * from box;
SQL

# A database in use: the -wal file has changes that are not in the database yet, after them a big
# change without an end, and after that remains from before.
sqlite3 w.sqlite <<'SQL'
pragma page_size = 512;
pragma journal_mode = wal;
pragma wal_autocheckpoint = 0;
create table t(a integer primary key, b);
with recursive n(i) as (select 1 union all select i + 1 from n where i < 70) insert into t select i, 'text ' || (i * 7919) from n;
create index tb on t(b);
pragma wal_checkpoint(restart);
insert into t values (200, 'the last one');
pragma cache_size = 1;
begin;
update t set b = b || '!' where a % 5 = 0;
.shell cp w.sqlite log.sqlite && cp w.sqlite-wal log.sqlite-wal
rollback;
SQL
rm w.sqlite

for f in *.sqlite; do
  cp "$f" /tmp/t.sqlite; if [ -f "$f-wal" ]; then cp "$f-wal" /tmp/t.sqlite-wal; fi
  echo "$f $(wc -c < "$f") $(sqlite3 /tmp/t.sqlite 'pragma integrity_check')"; rm -f /tmp/t.sqlite*
done
