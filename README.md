# BettingOutcome Archive to Data Warehouse ETL

This repository contains SQL scripts and stored procedures for transferring betting outcome data from the `SoccerProd.BettingOutcomeArchive` table to the `Soccer_dw_nightly.BettingOutcomeDW` data warehouse table.

## Overview

The ETL process extracts archived betting outcome data along with related reference data (betting markets, events, teams, players, sportsbooks) and loads it into the data warehouse for reporting and analysis.

## Files

### 1. `BettingOutcomeArchive_to_DW.sql`
Basic SQL script for data transfer with clear column mapping and comments.

**Use Case:** Quick one-time data loads or testing

**Features:**
- Simple INSERT INTO...SELECT statement
- Column-by-column mapping with comments
- Configurable batch ID and date archived
- TOP 1000 limit (remove for full load)

### 2. `BettingOutcomeArchive_to_DW_Production.sql`
Production-ready version with enhanced error handling and monitoring.

**Use Case:** Production ad-hoc loads with full error handling

**Features:**
- TRY...CATCH error handling
- Automatic batch ID generation
- Duplicate prevention (checks existing records)
- Performance optimization (NOLOCK hints)
- Execution statistics and timing
- Detailed logging

### 3. `usp_LoadBettingOutcomeDW.sql`
Stored procedure for scheduled and repeatable ETL operations.

**Use Case:** Daily/scheduled ETL jobs via SQL Server Agent

**Features:**
- Parameterized for full or incremental loads
- Debug mode for testing
- Automatic batch tracking
- Comprehensive error handling
- Execution summary result set
- Ready for SQL Server Agent scheduling

## Table Schema Mapping

### Source
- **Database:** SoccerProd
- **Table:** BettingOutcomeArchive
- **Related Tables:** BettingMarket, BettingEvent, Team, Player, SportsBook, and various type lookup tables

### Target
- **Database:** Soccer_dw_nightly (or CFB depending on environment)
- **Table:** BettingOutcomeDW
- **Constraint:** UNIQUE constraint on BettingOutcomeID

### Column Mapping

| DW Column | Source | Notes |
|-----------|--------|-------|
| BettingEventID | be.bettingeventid | |
| BettingOutcomeID | bo.BettingOutcomeId | Primary identifier (unique) |
| BettingMarketID | bm.bettingmarketid | |
| Season | be.season | |
| BettingEventTypeID | be.bettingeventtypeid | |
| BettingEventType | bet.NAME | Lookup table |
| BettingBetTypeID | bbt.bettingbettypeid | |
| BettingBetType | bbt.NAME | Lookup table |
| BettingMarketTypeID | bmt.bettingmarkettypeid | |
| BettingMarketType | bmt.NAME | Lookup table |
| BettingPeriodTypeID | bpt.bettingperiodtypeid | |
| BettingPeriodType | bpt.NAME | Lookup table |
| BettingOutcomeTypeID | bo.bettingoutcometypeid | |
| BettingOutcomeType | bot.NAME | Lookup table |
| SportsbookID | bo.sportsbookid | |
| BettingResultTypeID | bo.bettingresulttypeid | |
| BettingResultType | brt.NAME | Lookup table |
| BettingOutcomePlayerID | bo.playerid | |
| **BettingMarketPlayerID** | **bm.playerid** | **Added mapping** |
| FirstName | p.firstname | Player name |
| LastName | p.lastname | Player name |
| BettingOutcomeTeamID | bo.teamid | |
| BettingMarketTeamID | t.teamid | |
| TeamKey | t.[key] | |
| Payout | bo.payout | |
| Value | bo.[value] | |
| IsAvailable | bo.isavailable | |
| IsAlternate | bo.isalternate | |
| UnlistedTime | bo.unlistedtime | |
| Created | bo.created | |
| BettingMarketCreated | bm.created | |
| Updated | bo.updated | |
| BettingMarketUpdated | bm.updated | |
| NumberOfSportsbooks | bo.numberofsportsbooks | |
| SportsbookDescription1 | bo.sportsbookdescription1 | |
| SportsbookDescription2 | bo.sportsbookdescription2 | |
| SportsbookDescription3 | bo.sportsbookdescription3 | |
| Participant | bo.participant | |
| BettingSportsbookMarketID | bo.bettingsportsbookmarketid | |
| ConsensusSampleSize | bo.consensussamplesize | |
| **ResultValue** | **NULL** | **TODO: Map if source available** |
| SportsbookCreated | bo.sportsbookcreated | |
| SportsbookUpdated | bo.sportsbookupdated | |
| IsInPlay | bo.isinplay | |
| **ResultedTime** | **NULL** | **TODO: Map if source available** |
| SportsbookOutcomeID | bo.sportsbookoutcomeid | |
| SportsbookName | s.NAME | Sportsbook name |
| IsArchived | 1 (constant) | Archive flag |
| DateArchived | GETDATE() | Archive timestamp |
| BatchId | Auto-generated | Batch tracking |

## Usage

### Option 1: Basic Script
```sql
-- Edit BettingOutcomeArchive_to_DW.sql
-- Update @BatchId if needed
-- Remove TOP 1000 for full load
-- Execute in SSMS
```

### Option 2: Production Script
```sql
-- Execute BettingOutcomeArchive_to_DW_Production.sql in SSMS
-- Script will auto-generate BatchId
-- Includes full error handling
```

### Option 3: Stored Procedure (Recommended)

#### Initial Setup
```sql
-- 1. Create the stored procedure
USE [Soccer_dw_nightly]
GO
-- Execute usp_LoadBettingOutcomeDW.sql to create the procedure
```

#### Full Load (First Time)
```sql
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = NULL,  -- NULL = full load
    @Debug = 1;        -- 1 = show debug info
```

#### Incremental Load (Daily)
```sql
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = 1,     -- Last 1 day
    @Debug = 0;        -- 0 = production mode
```

#### Incremental Load (Weekly)
```sql
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = 7,     -- Last 7 days
    @Debug = 0;
```

## SQL Server Agent Job Setup

### Creating a Scheduled Job

1. **Open SQL Server Management Studio (SSMS)**
2. **Connect to your SQL Server instance**
3. **Expand SQL Server Agent** in Object Explorer
4. **Right-click Jobs** → **New Job**

### Job Configuration

#### General Tab
- **Name:** Load BettingOutcome Data Warehouse
- **Owner:** Your SQL Agent service account
- **Enabled:** ✓ Checked

#### Steps Tab
1. Click **New**
2. **Step name:** Execute ETL Procedure
3. **Type:** Transact-SQL script (T-SQL)
4. **Database:** Soccer_dw_nightly
5. **Command:**
```sql
EXEC [dbo].[usp_LoadBettingOutcomeDW]
    @DaysBack = 1,
    @Debug = 0;
```

#### Schedules Tab
1. Click **New**
2. **Name:** Daily at 2 AM
3. **Frequency:** Daily
4. **Occurs once at:** 02:00:00
5. **Start date:** Today's date

#### Notifications Tab (Optional)
- Configure email notifications on failure
- Requires Database Mail to be set up

## Data Validation

### Check Row Counts
```sql
-- Count source records
SELECT COUNT(*) AS SourceCount
FROM [SoccerProd].[dbo].[BettingOutcomeArchive];

-- Count DW records
SELECT COUNT(*) AS DWCount
FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW];

-- Count by batch
SELECT BatchId, COUNT(*) AS RecordCount, MIN(DateArchived) AS BatchDate
FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW]
GROUP BY BatchId
ORDER BY BatchId DESC;
```

### Verify Recent Load
```sql
SELECT TOP 100 *
FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW]
ORDER BY DateArchived DESC;
```

### Check for Missing Records
```sql
-- Find BettingOutcomeIDs in source but not in DW
SELECT bo.BettingOutcomeId
FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo
WHERE NOT EXISTS (
    SELECT 1
    FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW] dw
    WHERE dw.BettingOutcomeID = bo.BettingOutcomeId
);
```

## Important Notes

### Missing Columns
The following columns in the DW table are currently set to NULL:
- **ResultValue** - Source column not identified
- **ResultedTime** - Source column not identified

**Action Required:** If these fields should be populated, identify the source columns and update the scripts accordingly.

### Duplicate Prevention
- The target table has a **UNIQUE constraint** on `BettingOutcomeID`
- All scripts include duplicate checking via `LEFT JOIN...WHERE NULL` pattern
- If a duplicate is encountered, it will be skipped (not inserted)

### Performance Considerations
- **NOLOCK hints** are used on source tables for read-only access
- For large datasets, consider adding indexes on join columns
- Monitor execution time and adjust batch size if needed
- The stored procedure tracks execution duration

### Database Names
- Scripts assume **SoccerProd** for source database
- Scripts assume **Soccer_dw_nightly** for target database
- The CREATE TABLE statement shows **CFB** database
- **Verify and update database names** for your environment

## Troubleshooting

### Duplicate Key Errors
If you encounter unique constraint violations:
```sql
-- Check for existing records
SELECT BettingOutcomeID, COUNT(*) AS DuplicateCount
FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW]
GROUP BY BettingOutcomeID
HAVING COUNT(*) > 1;
```

### Performance Issues
- Check if indexes exist on join columns in source database
- Review execution plan in SSMS
- Consider running during off-peak hours
- For very large loads, implement batching (process in chunks)

### Connection Issues
- Verify linked server configuration if databases are on different servers
- Ensure SQL Agent service account has appropriate permissions
- Check network connectivity between servers

## Support

For issues or questions:
1. Review error messages in stored procedure output
2. Check SQL Server Agent job history
3. Review execution statistics
4. Verify database connectivity and permissions

## License

Copyright (c) 2025 gdawdy
Licensed under the MIT License
