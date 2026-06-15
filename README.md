# snowflake-dbt-pipeline

Production-ready data pipeline for healthcare analytics built on **Snowflake** and **dbt Core**. Implements a full medallion architecture (Raw → Staging → Intermediate → Marts) with SCD Type 2 member tracking, incremental claim loading, monthly eligibility facts, and an automated CI/CD pipeline via GitHub Actions.

---

## Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                        DATA FLOW                                    │
│                                                                     │
│  ┌──────────┐    ┌──────────┐    ┌────────────────┐    ┌────────┐  │
│  │   RAW    │───▶│ STAGING  │───▶│ INTERMEDIATE   │───▶│ MARTS  │  │
│  │          │    │          │    │                │    │        │  │
│  │ claims   │    │stg_claims│    │int_member_     │    │fact_   │  │
│  │ members  │    │stg_members    │  claims        │    │claims  │  │
│  │ eligib.  │    │stg_eligib│    │int_eligibility_│    │fact_   │  │
│  │ providers│    │          │    │  summary       │    │eligib. │  │
│  └──────────┘    └──────────┘    └────────────────┘    │dim_    │  │
│                                                         │members │  │
│  ┌──────────┐                    ┌────────────────┐    │dim_    │  │
│  │SNAPSHOTS │                    │    SEEDS       │    │provid. │  │
│  │member_   │───────────────────▶│provider_types  │───▶│        │  │
│  │snapshot  │    (SCD2)          │(reference data)│    └───┬────┘  │
│  └──────────┘                    └────────────────┘        │       │
│                                                             ▼       │
│                                                        ┌────────┐  │
│                                                        │   BI   │  │
│                                                        │ Tools  │  │
│                                                        └────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Stack

| Layer | Technology |
|---|---|
| Data Warehouse | Snowflake (multi-cluster) |
| Transformation | dbt Core 1.8 |
| CI/CD | GitHub Actions |
| Language | SQL, Jinja2, Python (for dbt) |
| Packages | dbt-utils, dbt-expectations |
| Source Control | Git / GitHub |

---

## June 2026 Compatibility Notes

- **dbt version**: Requires dbt-snowflake>=1.11.0 (fixes Snowflake column size change from May 2026)
- **Snowflake auth**: Password authentication deprecated August 31, 2026. This repo uses key-pair authentication only — see profiles.yml.example
- **Unit tests**: Uses dbt v1.8+ native unit testing (tests/unit/) alongside standard data tests
- **Snowflake column sizes**: Compatible with Snowflake's May 2026 default column size increase for string/binary types

---

## Project Structure

```
snowflake-dbt-pipeline/
├── dbt_project.yml              # Project config: materialisation defaults, tags, vars
├── profiles.yml.example         # Snowflake connection template (copy → profiles.yml)
├── packages.yml                 # dbt-utils + dbt-expectations
├── models/
│   ├── staging/                 # Views: rename, cast, filter nulls — one model per source table
│   ├── intermediate/            # Views/incremental: joins and aggregations across staging
│   └── marts/                   # Tables: final dimensions and facts for BI consumption
├── tests/                       # Singular tests (custom SQL assertions)
├── macros/                      # Reusable Jinja macros
├── snapshots/                   # SCD Type 2 tracking for member changes
├── seeds/                       # Small static reference CSV files
├── analyses/                    # Ad-hoc SQL compiled but not run automatically
└── .github/workflows/           # GitHub Actions CI pipeline
```

---

## Setup

### Prerequisites

- Python 3.9+
- A Snowflake account with a dedicated transform role and warehouse
- Git

### 1. Clone and install

```bash
git clone https://github.com/nitishponguluri-collab/snowflake-dbt-pipeline.git
cd snowflake-dbt-pipeline
pip install dbt-snowflake==1.8.*
```

### 2. Configure Snowflake credentials

```bash
cp profiles.yml.example profiles.yml
# Edit profiles.yml — fill in account, user, password, role, warehouse
```

> `profiles.yml` is gitignored. Never commit credentials.

### 3. Install dbt packages

```bash
dbt deps
```

### 4. Load seed data

```bash
dbt seed
```

### 5. Run the pipeline

```bash
# Full run
dbt run

# Specific layer
dbt run --select staging
dbt run --select intermediate
dbt run --select marts
```

### 6. Run tests

```bash
dbt test
```

---

## How to Run

| Command | Purpose |
|---|---|
| `dbt run` | Build all models in dependency order |
| `dbt run --select +fact_claims` | Build fact_claims and all its upstream models |
| `dbt test` | Run all schema tests and singular tests |
| `dbt test --select stg_claims` | Test a single model |
| `dbt snapshot` | Run SCD2 snapshots to capture member changes |
| `dbt docs generate && dbt docs serve` | Generate and browse the data catalogue |
| `dbt source freshness` | Check whether raw tables are within freshness SLAs |
| `dbt run --target prod` | Run against the production Snowflake environment |

---

## Key Patterns

### Incremental Models
`int_member_claims` uses `incremental` materialisation with `unique_key = 'claim_id'`. On the first run it processes all rows; subsequent runs only process claims loaded since the last run, keeping compute costs low as claim volume grows.

### SCD Type 2 Snapshots
`member_snapshot` captures point-in-time changes to member address, demographics, and plan. The `dim_members` dimension joins to the snapshot's current rows (`dbt_valid_to is null`) so fact tables can optionally look up historical member state at the time of a claim.

### Source Freshness
The `sources` block in `models/staging/schema.yml` declares freshness thresholds (warn after 12 h, error after 24 h). Run `dbt source freshness` in CI or on a schedule to alert on stale data before downstream models run.

### Cents → Dollars Macro
Financial amounts are stored as integers (cents) in staging and intermediate layers to avoid floating-point rounding. The `cents_to_dollars` macro converts to decimal dollars only at the mart layer, keeping the conversion logic in one place.

### Schema Naming (Dev vs Prod)
`macros/generate_schema_name.sql` overrides dbt's default schema logic. In dev each developer gets isolated schemas (`DBT_<USERNAME>_staging`, `DBT_<USERNAME>_marts`). In prod schemas are clean (`staging`, `marts`) with no prefix.

### Clustering
`fact_claims` and `fact_eligibility` declare `cluster_by` on their primary filter columns (`claim_date`/`eligibility_month` + `member_id`). Snowflake uses automatic clustering to keep micro-partitions pruned, reducing scan costs on time-range queries.

---

## Environments

| Target | Database | Schema prefix | Warehouse | Use |
|---|---|---|---|---|
| `dev` | `HEALTHCARE_DEV` | `DBT_<USERNAME>` | `TRANSFORM_WH` | Local development |
| `ci` | `HEALTHCARE_CI` | `DBT_CI_<PR#>` | `TRANSFORM_WH` | GitHub Actions PR checks |
| `prod` | `HEALTHCARE_PROD` | _(none)_ | `TRANSFORM_PROD_WH` | Production data |

---

## CI/CD

Every pull request to `main` triggers the GitHub Actions workflow (`.github/workflows/dbt_ci.yml`):

1. Spins up a fresh CI schema isolated by PR number
2. Runs `dbt deps` → `dbt seed` → `dbt run` → `dbt test`
3. Generates and uploads dbt docs as a build artifact
4. Drops the CI schema on completion (pass or fail)

Required GitHub Secrets: `SNOWFLAKE_ACCOUNT`, `SNOWFLAKE_USER`, `SNOWFLAKE_PASSWORD`, `SNOWFLAKE_ROLE`, `SNOWFLAKE_WAREHOUSE`.

---

## HIPAA Compliance Notes

This pipeline follows patterns consistent with HIPAA data handling for Protected Health Information (PHI):

- **No PHI in seeds or analyses outputs** — reference data only; PHI stays in Snowflake at rest.
- **Role-based access control** — `TRANSFORMER_ROLE` has read access to `RAW` and write access to `STAGING`/`INTERMEDIATE`/`MARTS` only. BI roles are granted read-only on `MARTS`.
- **Snowflake encryption** — all data at rest is AES-256 encrypted; TLS in transit.
- **Audit logging** — Snowflake `QUERY_HISTORY` and `ACCESS_HISTORY` views provide full audit trails; `query_tag` is set per environment for attribution.
- **No credentials in code** — `profiles.yml` is gitignored; CI credentials flow through GitHub Secrets.
- **Data minimisation** — PHI columns (name, DOB, address) are present only in `dim_members`; fact tables carry `member_id` foreign keys rather than copying demographics.

> This repository provides transformation patterns only and does not replace a formal HIPAA compliance programme. Consult your compliance officer before handling real PHI.
