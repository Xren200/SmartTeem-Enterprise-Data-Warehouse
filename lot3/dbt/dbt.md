# dbt

## setup
This project uses `dbt/profiles.yml` in the local `dbt/` folder.
This profile reads Snowflake connection values from environment variables using `env_var(...)`, so credentials are not stored directly in the file.

### Required environment variables
- `SNOWFLAKE_ACCOUNT`
- `SNOWFLAKE_USER`
- `SNOWFLAKE_PASSWORD`
- `SNOWFLAKE_ROLE`
- `SNOWFLAKE_WAREHOUSE`
- Optional:
  - `SNOWFLAKE_DATABASE` (default: `SOC`)
  - `SNOWFLAKE_SCHEMA` (default: `PUBLIC`)

### Load `.env` in PowerShell
From the project root:

```powershell
Get-Content .env | ForEach-Object {
  if ($_ -and -not $_.StartsWith('#')) {
    $parts = $_ -split '=', 2
    Set-Item -Path Env:$($parts[0]) -Value $parts[1]
  }
}
$env:DBT_PROFILES_DIR = "$PWD\dbt"
```

Then run dbt:

```powershell
dbt run --models 4_soc.r_room
```

### Load `.env` in bash
From the project root:

```bash
set -o allexport
source .env
set +o allexport
export DBT_PROFILES_DIR="$(pwd)/dbt"
dbt run --models 4_soc.r_room
```

### Notes
- If you want to use the standard dbt profile location instead, copy `dbt/profiles.yml` to `~/.dbt/profiles.yml`.
- Keep `.env` out of git; it is already ignored in `.gitignore`.
