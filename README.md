<!--
SPDX-FileCopyrightText: Copyright (c) 2026, MORNA DIGITAL SERVICES,LLC.
All rights reserved.
SPDX-License-Identifier: Apache-2.0
-->

<p align="center">
  <a href="https://mornadb.com"><img src="assets/mornadb-wordmark.svg" width="188" height="36" alt="mornaDB"></a>
</p>

<p align="center">
  <a href="https://github.com/MornaDB/mornadb-public/actions/workflows/lint.yml"><img src="https://github.com/MornaDB/mornadb-public/actions/workflows/lint.yml/badge.svg?branch=main" alt="Lint"></a>
  <a href="https://github.com/MornaDB/mornadb-public/actions/workflows/results.yml"><img src="https://github.com/MornaDB/mornadb-public/actions/workflows/results.yml/badge.svg?branch=main" alt="Results JSON"></a>
  <!-- release-badge --><a href="https://github.com/MornaDB/mornadb-public/releases/tag/v0.1.0"><img src="https://img.shields.io/badge/release-0.1.0-brightgreen" alt="Release 0.1.0"></a><!-- /release-badge -->
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue" alt="License: Apache-2.0"></a>
  <a href="https://beta.mornadb.com/"><img src="https://img.shields.io/badge/try-the%20beta-6d5dfc" alt="Try the MornaDB beta"></a>
  <a href="https://github.com/MornaDB/mornadb-public/stargazers"><img src="https://img.shields.io/github/stars/MornaDB/mornadb-public?style=social" alt="Star MornaDB on GitHub"></a>
</p>

## MornaDB

MornaDB is a database for applications, analytics and AI. It learns what your
tables mean, runs queries, searches and models where the data lives, and
enforces your access rules on every request. Use it as your primary database
or connect it to an existing one. See [mornadb.com](https://mornadb.com).

Our vision is for MornaDB to replace the middleware that sits between
databases and LLMs. An LLM connects safely to MornaAssistant, which runs on
top of MornaDB, so it can understand your business from your data without
complex agent prompts, agent runtimes or integration code.

We started this journey in 2025, when we realised that even a simple
LLM-based application needed three databases, OLTP, OLAP and a vector
database, to keep conversation intelligence for a business. Postgres itself
is free, but the infrastructure is not, and connection-pooling limits forced
us onto bigger machines than our traffic needed. We liked how serverless
databases work, so we built a new storage system for AI that lets an LLM
connect to MornaDB and ask questions.

MornaDB can serve as your knowledge base, your database and your ML
framework. Train a model with one command; once automated learning has scored
your feature sets, get predictions, recommendations and classifications with
a plain query, with no GPU cost.

MornaDB's storage design is patent pending. So is its method for interacting
with frontier models, which uses algorithms to improve the accuracy and
latency of long agentic conversations.

## The problem

Frontier models have immense reasoning capabilities. Yet coding makes up
about a third of all Claude usage, its largest single use, while only 11% of
S&P 500 companies had AI deeply integrated into their business processes in
2025. The gap between those two numbers is the data, for three reasons.

**LLMs can't see the data.** A model receives only what each request sends
it. A full 1-million-token context window holds about 2.5 MB of table data,
roughly 25,000 rows of 100 bytes each; a table of 10 million rows is 400
times that. So an LLM can't produce deep insights on large volumes of data
within its context limit.

**AI can't understand the data without manual work.** Data reaches an LLM
without four things: which columns matter, how tables join, what each value
means, and who may see it. Companies write these by hand into semantic
layers, APIs, prompts, bots and pipelines, so an agent answers only what its
prompts and its context window were set up for. Every new question needs
agent runtime and pipeline changes. Non-generative AI projects take 33.6
weeks from idea to production, and Gartner predicts that through 2026
organizations will abandon 60% of AI projects that lack AI-ready data.

**The workarounds cost money, and skipping them leaks data.** Most companies
running LLM integrations lack fine-grained control over whose prompts can
reach which data at agent runtime. Snowflake and Databricks offer it, but
running both means three catalogues that share no permissions, and Snowflake
bills three kinds of compute in two kinds of credit. Skip those products and
sensitive business data goes to external tools: 39.7% of workplace AI
interactions involve sensitive data (Cyberhaven), and organizations in IBM's
high shadow-AI group pay $670,000 more per breach than those in its low
group.

Sources: [Cyberhaven, 2026 AI Adoption and Risk Report](https://www.cyberhaven.com/blog/sensitive-data-flowing-into-ai-tools) ·
[IBM, Cost of a Data Breach 2025](https://newsroom.ibm.com/2025-07-30-ibm-report-13-of-organizations-reported-breaches-of-ai-models-or-applications,-97-of-which-reported-lacking-proper-ai-access-controls) ·
[Gartner, time from idea to production](https://www.gartner.com/en/documents/6588002)

## The solution

MornaDB answers each of the three inside the database.

**The model doesn't need the rows.** MornaDB runs the query, search or model
where the data lives and returns the answer, through Morna Assistant, APIs
and SQL. Pair MornaDB with your favourite LLM in your day-to-day work and ask
questions of a 10-million-row table, 400 times what a context window holds:
MornaDB does the heavy lifting your LLM integration needs. If you have just
migrated your databases to another vendor, you can still attach your existing
PostgreSQL databases and Iceberg tables with no migration, enable semantic
understanding, and pair your LLM with Morna Assistant.

**The meaning fills itself in.** MornaDB profiles every table and derives its
keys, its joins, its grain and the meaning of each column, and keeps only the
wording the data supports. A data team keeps or dismisses each derived
meaning in the console and turns the kept ones into facts (business-specific
meanings), instead of writing a semantic layer by hand.

**One engine, one set of rules.** Bring all your databases into the Unified
Catalogue and define access control and policies for each role in one place,
the Morna Console. When a user calls MornaDB, the query runs with that
individual's access, not only a shared role's. You define what each user's
LLM can access, and you can observe and track every request. MornaDB's
governance also flags queries that are each allowed on their own but
together reveal unapproved information, and tells you when an agent deduces
facts it shouldn't.

> "When I built Camorna, an ad intelligence platform, every answer needed
> three systems: PostgreSQL, BigQuery and a Python pipeline for each
> objective, and the model saw only what fit in its prompt. MornaDB makes the
> database the part that understands the data, so a team stops rebuilding
> context for every question."
> — Raveen Govindasamy, founder of MornaDB

## How it works

- **Database type, native or external.** Use native MornaDB as the single
  store for your OLTP workloads, in place of PostgreSQL, SQL Server, DynamoDB
  or Oracle, so you stop paying for separate systems for analytics and
  semantics. MornaDB creates read replicas for reads, and writes (`INSERT`,
  `UPDATE`, `DELETE`) go to the primary. Use external MornaDB to connect your
  existing database, which stays the source of truth. MornaDB creates
  MornaCompute for that database so you can use it for OLAP and AI, and you
  can migrate it to native MornaDB later if you don't want to pay for two
  infrastructures.
- **Understand.** The catalogue derives the meaning of every table, column
  and relationship a reader may see, and semantic indexes update as data is
  written. `CREATE RELATIONSHIP` declares how tables connect, and the engine
  rebuilds the meaning along it on a schedule or after a set share of the
  data changes.
- **Ask.** Morna Assistant turns a question into SQL grounded in the
  catalogue and runs it as the person asking. It improves through
  reinforcement learning: each answer an analyst accepts, and each customer
  response to an answer, teaches it to answer better next time. AI agents
  connect over MCP with a scoped session, not an admin key.
- **Predict and explain.** `CREATE MODEL` trains classification, regression
  and ranking models from the database's own history, builds features along
  relationships and validates on held-out time. `PREDICT BY` and
  `REASONS BY` work in any `SELECT`, and models are versioned, activated and
  rolled back like any other database object. Trace each prediction or
  recommendation score to the reasons behind it, so you can understand the
  model's behaviour. Models retrain at the frequency you set, and a new
  version goes live only when it beats the current one on held-out data;
  otherwise the current version stays. There is no inference cost at request
  time: a prediction is a lookup.
- **Recommend.** Ranking models along a relationship, such as customer to
  product, return the next item for every entity, scored in batch and served
  by lookup, so a recommendation has no inference cost at request time. Each
  retrain uses your latest outcomes, toward the objective you set in
  `CREATE MODEL`, and a new version goes live only when it beats the current
  one.
- **Govern every AI path.** Grants, classifications, column masks, PII flags
  and row filters apply to search, training and scoring as well as to
  queries. Each of the 11 governance guarantees has a named test.
- **Connect what you already run.** PostgreSQL (including Google Cloud SQL)
  and Iceberg tables through a REST catalog such as Apache Polaris. Attached
  tables get search, analytics and predictions, while transactions stay with
  the source system.
- **One engine underneath.** Native MornaDB runs serializable transactions,
  columnar analytics and vector search on the same tables, reached through
  the PostgreSQL wire protocol, Arrow Flight SQL, an HTTP and gRPC key API,
  and MCP. A commit is durable only when both the row and its semantics are
  written to durable storage.

## Semantics: what your data means

A database knows names and types: `orders.status` is a one-letter text
column. A business knows that `C` means a contract still running, that a
repeat customer is one with a second order inside 90 days, and that `orders`
and `invoices` in two different databases describe the same sale. MornaDB
keeps that second kind of knowledge next to the data, as **facts**, and uses
it everywhere the data is used.

### Facts

A fact is one statement about your data that a person or a program can
check. There are two kinds.

- **Stored facts** describe what is already in the database:
  - tables and views, and what each one holds;
  - keys, and the columns two tables join on;
  - code values and their meanings (`PRIJEM` is a credit, `VYBER` a debit);
  - relationships, with a verb and a cardinality: a customer *places* many
    orders.
- **Derived facts** describe what the data adds up to:
  - measures, such as gross order amount per month;
  - segments, such as repeat customers;
  - time series, rankings and windows;
  - models trained on the data;
  - concepts that span databases, such as one customer across a CRM and a
    billing system.

Each fact keeps where it came from (a profile of the data, a person, a
document, a model) and the SQL that reproduces it, so anyone can check it.

### Where facts come from

- **Profiling.** MornaDB profiles each table and suggests keys, joins,
  column meanings and code-value meanings. Your team keeps or dismisses each
  suggestion; nothing is applied without review.
- **Your team.** Declare relationships, measures and segments directly. A
  relationship needs only tables and columns that exist; it does not need a
  declared foreign key, because real schemas often have none.
- **Your documents.** Connect uploaded documents (Word, Markdown, JSON,
  HTML), S3 or GCS buckets, or Confluence. MornaDB starts from the names and
  values already in your database and pulls the passages that explain them.
  It does not invent facts from a document on its own, and every fact taken
  from a document cites its passage.

### Connect your other databases

Your data does not have to move into MornaDB to gain meaning. Connect an
existing database and MornaDB treats it as one more database in your account,
next to the ones it stores itself.

1. In the console, open **Databases** and choose **Connect an existing
   database**.
2. Pick where it runs:
   - **PostgreSQL:** Google Cloud SQL, Amazon RDS or Aurora, Supabase, or a
     self-hosted or on-premises server. For Google Cloud and AWS, MornaDB
     finds your instances through a linked account and builds a private path
     to them; elsewhere you give host, port and credentials.
   - **Apache Iceberg:** a REST catalog and a namespace.
3. Choose **Test connection**, then **Connect**. The credentials are kept
   encrypted and are never written to the engine's disk.

Once connected:

- Its tables appear under **Semantic catalogue**, each marked with where it
  came from and which version of the source MornaDB last read.
- You query them in the same SQL editor, by `database.schema.table`, and can
  join them with tables in your other databases.
- MornaDB profiles them and suggests meanings and relationships, as for its
  own tables.
- A connected database is read-only from MornaDB: analytics, search and
  models, but no writes or transactions. Your application keeps writing to
  the source as before.
- New connections start with no access: nobody sees a table until a grant
  allows it.

### Confirm or add semantics

Suggestions are never applied silently; a person confirms each one.

- **Relationships.** Under **Semantic catalogue**, **Suggested
  relationships** lists the joins MornaDB found. **Accept** one, **Accept
  all**, or **Dismiss**. To add your own, choose **New relationship**, or use
  SQL:

  ```sql
  CREATE RELATIONSHIP purchases AS
  SELECT c.id AS customer_id, o.id AS order_id
  FROM customers c
  JOIN orders o ON o.customer_id = c.id;
  ```

- **Facts.** Open **Facts** to see every fact in the account, as a **List**
  or a **Graph**, filtered to what you are allowed to see. Pick a stage (for
  example production) to see its values.
  - For each suggested fact, choose **Keep** or **Dismiss**.
  - Choose **Add fact** to state one yourself: a code value's meaning, a
    measure, a segment or a concept.
  - On a table, choose **Derive a fact from this table…** to define a
    measure or segment from it, or **Create relationship…** to link it to
    another table.
  - On a database, choose **Relate to another database…** to say that two
    databases describe the same things, such as customers in a CRM and in
    billing.

### Connect your business documents

The meaning of your data often lives in documents: a wiki page that defines
"active customer", a spec that lists what each status code means. Connect
them and MornaDB uses them to explain your data.

1. In the console, open **Settings**, then **Connectors**.
2. Add a source:
   - **Upload files:** Word, Markdown, JSON or HTML documents.
   - **Connect cloud storage:** an Amazon S3 or Google Cloud Storage bucket.
   - **Connect Confluence:** Atlassian Cloud or Data Center spaces.
3. Set how often it syncs. Each sync reads new and changed documents and
   splits them into passages that can be searched.

MornaDB then looks for passages that explain the names and values already in
your databases: a passage defining `status = 'C'`, or describing how
`gross_amount` is calculated. Matches are offered as suggested facts, each
citing the passage it came from, for you to keep or dismiss. A document
never creates a fact on its own.

### At account scale

Facts are defined once per logical table and apply to each copy of it (for
example dev, test and production). When copies disagree, for example a code
value that means one thing in production and another in test, MornaDB shows
the difference as a conflict to resolve instead of picking one silently.
Facts are kept per account, so a concept can span many databases.

### Where facts are used

- **SQL.** Analysts and applications query with the same definitions instead
  of re-deriving them in every report.
- **Search.** Questions find the tables, columns and passages that answer
  them.
- **Models.** `CREATE MODEL` trains on your tables and their relationships;
  predictions, recommendations and classifications are then read back with a
  plain query.
- **Assistants and agents.** An LLM you connect asks MornaDB questions in
  business terms and gets answers built from checked facts, not from guesses
  about column names.

### Facts follow your access rules

A fact never grants access to the data it describes. Facts, their counts and
the passages behind them are filtered by the same grants as the data, so a
person who cannot read a table cannot learn its contents through its facts.

## This repository

The public kit for checking MornaDB's published benchmark numbers on your own
machine: the release binary and its checksum, the exact scripts that produced
the numbers, the raw results, and the report. **The engine source is not
here and is not needed.** The MornaDB source repository stays private.

## Latest results

[ClickBench](https://benchmark.clickhouse.com/), 100 million rows, on
ClickBench's reference machine (AWS `c6a.4xlarge`: 16 vCPU, 32 GB, 500 GB
gp2), run by ClickBench's own driver on 8 Dec 2026. MornaDB runs as a server,
installed single-node with `--standalone`, and is queried with `psql`.

| Measure | Result |
| --- | --- |
| Hot run, sum of 43 queries | 19.16 s |
| Cold run, sum of 43 queries | 99.92 s |
| Load (one `COPY` from `hits.parquet`) | 271.0 s |
| Data size | 12.57 GB |
| Concurrent, 10 connections for 600 s | 0.385 queries/s, no errors |

Raw output: [`benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server/`](benchmarks/clickbench/results/2026-12-08-aws-c6a.4xlarge-server/).
Per-query times, caveats and what has not been measured are in
[`REPORT.md`](REPORT.md).

## Current release

<!-- current-release -->
Current release: **0.1.0** (2026-12-08), linux-x86_64-v3, [download](https://github.com/MornaDB/mornadb-public/releases/download/v0.1.0/morna-db), sha256 `6ac82746608f0adbb28ef90f686fe814ef75bd1817bc5f757dd1d8d3a6b933ca`
<!-- /current-release -->

Linux x86-64 only; the build needs a CPU with AVX2 (x86-64-v3). The same
values are in [`VERSION`](VERSION) and [`bin/SHA256SUMS`](bin/SHA256SUMS),
and each release is listed in [`CHANGELOG.md`](CHANGELOG.md). A release
workflow opens a pull request that updates all of them together; see
[`DEVELOPING.md`](DEVELOPING.md#binary-releases).

## Contents

| Path | What it is |
| --- | --- |
| [`bin/`](bin/) | `SHA256SUMS` for the release binary `morna-db`; the binary itself is a release asset, fetched by the scripts |
| [`VERSION`](VERSION), [`CHANGELOG.md`](CHANGELOG.md) | The current release and the history of releases |
| [`benchmarks/clickbench/clickbench-submission/mornadb/`](benchmarks/clickbench/clickbench-submission/mornadb/) | The ClickBench entry, in ClickBench's own layout, run unchanged by its driver |
| [`benchmarks/clickbench/results/`](benchmarks/clickbench/results/) | Raw output of the published round |
| [`docker/`](docker/) | Run the ClickBench entry in a container |
| [`scripts/`](scripts/) | Verify the binary, update a release, scan for secrets |
| [`REPORT.md`](REPORT.md), [`METHODOLOGY.md`](METHODOLOGY.md), [`DATASETS.md`](DATASETS.md) | The published numbers and caveats, how they were produced, and where the data comes from |
| [`benchmarks/clickbench/CLICKBENCH-CONFORMANCE.md`](benchmarks/clickbench/CLICKBENCH-CONFORMANCE.md) | How the entry meets each of ClickBench's rules |
| [`LICENSE`](LICENSE), [`LICENSE-BINARY.md`](LICENSE-BINARY.md) | Apache-2.0 for the scripts, queries and documents; proprietary terms for the binary |

## Run it yourself

All three ways run the same entry with ClickBench's own driver. The binary
needs Linux x86-64 with AVX2; the full dataset needs about 30 GB of RAM and
30 GB of free disk. Details, including expected run times, are in
[`DEVELOPING.md`](DEVELOPING.md#running-the-clickbench-entry).

**On any Linux x86-64 machine**, from a ClickBench checkout:

```bash
git clone https://github.com/ClickHouse/ClickBench
cp -R benchmarks/clickbench/clickbench-submission/mornadb ClickBench/mornadb
cd ClickBench/mornadb
./benchmark.sh 2>&1 | tee log.txt
./make-json.sh "$(hostname)" log.txt
```

`./install` downloads the release binary and refuses to run it unless its
SHA-256 matches.

**In Docker** (see [`docker/README.md`](docker/README.md)):

```bash
docker compose -f docker/compose.yml build
docker compose -f docker/compose.yml run --rm clickbench full
```

**On ClickBench's reference machine** in your own AWS account:

```bash
bash benchmarks/clickbench/clickbench-submission/launch-aws.sh
```

It starts a `c6a.4xlarge`, runs the entry, copies the results back and
terminates the instance.

To check a downloaded binary against the published checksum:

```bash
scripts/verify-binaries.sh --fetch
```

Numbers from Docker on macOS or Windows, or from other hardware, are not
comparable with the published round.

If you reproduced the numbers, or this kit helped you, please
[star the repository](https://github.com/MornaDB/mornadb-public/stargazers):
it helps other people find it. To try MornaDB itself, join the
[beta](https://beta.mornadb.com/).

## Reporting a result or a discrepancy

Open an issue with your `log.txt`, the results JSON, `machine.txt` if you
have it, and the SHA-256 of the binary you ran. A query that fails or returns
a different answer is a correctness finding and matters more than any timing.

For questions, use [Discussions](https://github.com/MornaDB/mornadb-public/discussions):
ask in [Q&A](https://github.com/MornaDB/mornadb-public/discussions/categories/q-a),
and post the numbers you got on your own hardware in
[Show and tell](https://github.com/MornaDB/mornadb-public/discussions/categories/show-and-tell).

## License

The scripts, queries and documents in this repository are licensed under the
[Apache License 2.0](LICENSE). The distributed binaries are proprietary and
licensed only for benchmark validation; see
[`LICENSE-BINARY.md`](LICENSE-BINARY.md).

## Contributing

The engine source is private; this repository takes reproduction reports
and fixes to the scripts and documents. See [`CONTRIBUTING.md`](CONTRIBUTING.md)
and [`DEVELOPING.md`](DEVELOPING.md).

## Code of conduct

This project follows the [Contributor Covenant 2.1](CODE_OF_CONDUCT.md).

## Security

Report vulnerabilities privately, never in a public issue. See
[`SECURITY.md`](SECURITY.md).
