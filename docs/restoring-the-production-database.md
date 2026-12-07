# Restoring the production database

Production is the Heroku Postgres add-on on the `monolithium` app, on an
Essential plan. Essential has no rollback, forks or followers, so the only way
back is a logical backup from `heroku pg:backups`. The "Continuous Protection"
line in `heroku pg:info` is Heroku's own disaster recovery, not something we
can restore from.

These commands use your Heroku login. Run them yourself.

## 1. Check there is a backup to restore

```sh
heroku pg:backups:schedules -a monolithium
heroku pg:backups -a monolithium
```

The newest backup's time is how much data a restore loses. If there is no
schedule, that is the first thing to fix.

## 2. Take a backup of the current state

Before restoring anything, capture what is there now, so the restore can be
undone:

```sh
heroku pg:backups:capture -a monolithium
```

## 3. Restore a backup into a scratch app

Restore into a throwaway app first. It shows exactly what you would get back
and leaves production alone. Match production's Postgres version, because a
new add-on gets the newest one:

```sh
heroku pg:info -a monolithium | grep "PG Version"
heroku apps:create monolithium-restore --no-remote
heroku addons:create heroku-postgresql:essential-1 -a monolithium-restore --wait -- --version=17
heroku pg:backups:restore monolithium::BACKUP_ID DATABASE_URL -a monolithium-restore --confirm monolithium-restore
```

A 310 MB backup took under two minutes to restore. Check the result with a
query, not `pg:info`, which can report an empty database for a while after a
restore:

```sh
heroku pg:psql -a monolithium-restore -c "select count(*) from financial_transactions"
```

The database costs about a cent an hour until step 6 removes it.

## 4. Recover one deleted financial account

Use this when a single account was deleted, for example through the API. It
puts back the account, its statements and its transactions under their
original ids and leaves the rest of the database alone. Nothing written to that
account after the backup comes back.

Export the account's rows from the scratch app, replacing `ID`:

```sh
heroku pg:psql -a monolithium-restore <<'SQL'
\copy (select * from financial_accounts where id = ID) to 'account.csv' csv
\copy (select * from financial_statements where financial_account_id = ID) to 'statements.csv' csv
\copy (select * from financial_transactions where financial_account_id = ID) to 'transactions.csv' csv
SQL
```

Load them into production in one transaction:

```sh
heroku pg:psql -a monolithium <<'SQL'
\set ON_ERROR_STOP on
begin;
\copy financial_accounts from 'account.csv' csv
\copy financial_statements from 'statements.csv' csv
\copy financial_transactions from 'transactions.csv' csv
commit;
SQL
```

`select *` relies on the columns being in the same order in both databases. If
a migration has changed these tables since the backup, list the columns in both
the export and the load.

## 5. Or roll the whole database back

This replaces everything in production with the backup. Everything written
since the backup is lost, so prefer step 4 when the damage is contained. Note
the worker count from `heroku ps -a monolithium` first, so you can scale back
to it.

```sh
heroku maintenance:on -a monolithium
heroku ps:scale worker=0 -a monolithium
heroku pg:backups:restore BACKUP_ID DATABASE_URL -a monolithium --confirm monolithium
heroku ps:scale worker=1 -a monolithium
heroku maintenance:off -a monolithium
```

## 6. Clean up

```sh
heroku apps:destroy monolithium-restore --confirm monolithium-restore
rm account.csv statements.csv transactions.csv
```

The CSVs hold production data, so don't leave them lying around.
