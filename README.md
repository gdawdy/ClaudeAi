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

### 3. `usp_LoadBettingOutcomeDW.sql` ⭐ RECOMMENDED
Stored procedure with batch processing for scheduled and repeatable ETL operations.

**Use Case:** Daily/scheduled ETL jobs via SQL Server Agent - handles large datasets efficiently

**Features:**
- ✅ **Batch Processing** - Processes records in configurable chunks (default 10,000)
- ✅ **Fully Rerunnable** - Automatically skips already processed records
- ✅ **Resume Capability** - Can be safely interrupted and resumed
- ✅ **Progress Tracking** - Real-time logging of batch progress
- Parameterized for full or incremental loads
- Configurable batch size (@BatchSize parameter)
- Debug mode for testing
- Automatic batch tracking
- Comprehensive error handling with recovery guidance
- Performance metrics (rows/second)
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

### Option 3: Stored Procedure with Batch Processing (⭐ RECOMMENDED)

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
    @DaysBack = NULL,    -- NULL = full load
    @BatchSize = 10000,  -- Process 10,000 records per batch
    @Debug = 1;          -- 1 = show debug info
```

#### Incremental Load (Daily)
```sql
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = 1,       -- Last 1 day
    @BatchSize = 10000,  -- Process 10,000 records per batch
    @Debug = 0;          -- 0 = production mode
```

#### Incremental Load (Weekly)
```sql
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = 7,       -- Last 7 days
    @BatchSize = 50000,  -- Larger batches for weekly loads
    @Debug = 0;
```

#### Resume Interrupted Load (Rerunnable)
```sql
-- If the load was interrupted or failed, simply rerun the same command
-- The procedure automatically skips already processed records
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = NULL,
    @BatchSize = 10000,
    @Debug = 0;
```

### Batch Size Guidelines

Choose batch size based on your dataset:

| Dataset Size | Recommended Batch Size |
|--------------|------------------------|
| < 100K records | 10,000 |
| 100K - 1M records | 50,000 |
| > 1M records | 100,000 |

**Factors to Consider:**
- Available server memory
- Network speed (if databases are on different servers)
- Transaction log size
- Concurrent database activity
- Start with 10,000 and adjust based on performance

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
    @DaysBack = 1,       -- Daily incremental load
    @BatchSize = 10000,  -- Process in batches of 10,000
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

## Rerunnability & Recovery

### ✅ Safe to Rerun
The stored procedure (`usp_LoadBettingOutcomeDW`) is **fully rerunnable**:

- **Automatic Skip Logic**: Uses `LEFT JOIN` to check existing records before inserting
- **No Duplicate Risk**: Skips any `BettingOutcomeID` already in the data warehouse
- **Resume from Failure**: If interrupted, simply rerun with the same parameters
- **Progress Preserved**: Previously loaded batches remain intact

### Recovery Scenarios

#### Scenario 1: Job Times Out or is Cancelled
```sql
-- Simply rerun the same command - it will continue where it left off
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = NULL,
    @BatchSize = 10000,
    @Debug = 0;

-- The procedure will:
-- 1. Count remaining unprocessed records
-- 2. Process only the records not yet loaded
-- 3. Skip all previously processed records
```

#### Scenario 2: Error During Processing
```sql
-- Check the error message in the output
-- Fix any underlying issues (network, permissions, etc.)
-- Rerun the exact same command
EXEC usp_LoadBettingOutcomeDW
    @DaysBack = NULL,
    @BatchSize = 10000,
    @Debug = 1;  -- Use debug mode to see progress

-- The procedure will resume from where it stopped
```

#### Scenario 3: Verify What's Remaining
```sql
-- Check how many records still need to be processed
SELECT COUNT(*)
FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo
WHERE NOT EXISTS (
    SELECT 1
    FROM [Soccer_dw_nightly].[dbo].[BettingOutcomeDW] dw
    WHERE dw.BettingOutcomeID = bo.BettingOutcomeId
);
```

### Batch Processing Benefits

1. **Memory Efficient**: Processes large datasets without overwhelming memory
2. **Progress Tracking**: See real-time batch completion messages
3. **Interruptible**: Can stop and resume without data loss
4. **Performance Tuning**: Adjust batch size based on system performance
5. **Transaction Size**: Smaller transactions reduce log file growth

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
- **Adjust Batch Size**: Try larger batches (50,000 or 100,000) for better throughput
- **Check Indexes**: Ensure indexes exist on join columns in source database
- **Review Execution Plan**: Use SSMS to analyze query performance
- **Off-Peak Hours**: Run during low-activity periods
- **Monitor Progress**: Use `@Debug = 1` to see per-batch timing
- **Network Speed**: If databases are on different servers, network may be bottleneck
```sql
-- Try different batch sizes to find optimal performance
EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 50000, @Debug = 1;
EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 100000, @Debug = 1;
```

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
