/***********************************************************************************************
 * Script: BettingOutcomeArchive to Data Warehouse ETL
 * Purpose: Transfer betting outcome data from SoccerProd.BettingOutcomeArchive
 *          to Soccer_dw_nightly.BettingOutcomeDW
 *
 * Source Database: SoccerProd
 * Target Database: Soccer_dw_nightly (or CFB based on your environment)
 *
 * Notes:
 * - This script uses INSERT INTO...SELECT for data transfer
 * - BettingMarketPlayerID is populated from bm.playerid
 * - ResultValue and ResultedTime are set to NULL (update if source is known)
 * - BatchId can be parameterized or updated based on your batching logic
 * - Remove TOP 1000 for full data transfer
 ***********************************************************************************************/

-- Target Database (update database name as needed: Soccer_dw_nightly or CFB)
USE [Soccer_dw_nightly]
GO

-- Optional: Declare batch tracking variable
DECLARE @BatchId BIGINT = 1; -- Update this based on your batching logic
DECLARE @DateArchived DATETIME = GETDATE();
DECLARE @RowsInserted INT;

-- Insert data from SoccerProd to Data Warehouse
INSERT INTO [dbo].[BettingOutcomeDW] (
    [BettingEventID],
    [BettingOutcomeID],
    [BettingMarketID],
    [Season],
    [BettingEventTypeID],
    [BettingEventType],
    [BettingBetTypeID],
    [BettingBetType],
    [BettingMarketTypeID],
    [BettingMarketType],
    [BettingPeriodTypeID],
    [BettingPeriodType],
    [BettingOutcomeTypeID],
    [BettingOutcomeType],
    [SportsbookID],
    [BettingResultTypeID],
    [BettingResultType],
    [BettingOutcomePlayerID],
    [BettingMarketPlayerID],
    [FirstName],
    [LastName],
    [BettingOutcomeTeamID],
    [BettingMarketTeamID],
    [TeamKey],
    [Payout],
    [Value],
    [IsAvailable],
    [IsAlternate],
    [UnlistedTime],
    [Created],
    [BettingMarketCreated],
    [Updated],
    [BettingMarketUpdated],
    [NumberOfSportsbooks],
    [SportsbookDescription1],
    [SportsbookDescription2],
    [SportsbookDescription3],
    [Participant],
    [BettingSportsbookMarketID],
    [ConsensusSampleSize],
    [ResultValue],
    [SportsbookCreated],
    [SportsbookUpdated],
    [IsInPlay],
    [ResultedTime],
    [SportsbookOutcomeID],
    [SportsbookName],
    [IsArchived],
    [DateArchived],
    [BatchId]
)
SELECT TOP 1000  -- Remove TOP clause for full data transfer
    be.bettingeventid,                              -- BettingEventID
    bo.BettingOutcomeId,                            -- BettingOutcomeID
    bm.bettingmarketid,                             -- BettingMarketID
    be.season,                                      -- Season
    be.bettingeventtypeid,                          -- BettingEventTypeID
    bet.NAME,                                       -- BettingEventType
    bbt.bettingbettypeid,                           -- BettingBetTypeID
    bbt.NAME,                                       -- BettingBetType
    bmt.bettingmarkettypeid,                        -- BettingMarketTypeID
    bmt.NAME,                                       -- BettingMarketType
    bpt.bettingperiodtypeid,                        -- BettingPeriodTypeID
    bpt.NAME,                                       -- BettingPeriodType
    bo.bettingoutcometypeid,                        -- BettingOutcomeTypeID
    bot.NAME,                                       -- BettingOutcomeType
    bo.sportsbookid,                                -- SportsbookID
    bo.bettingresulttypeid,                         -- BettingResultTypeID
    brt.NAME,                                       -- BettingResultType
    bo.playerid,                                    -- BettingOutcomePlayerID
    bm.playerid,                                    -- BettingMarketPlayerID (added)
    p.firstname,                                    -- FirstName
    p.lastname,                                     -- LastName
    bo.teamid,                                      -- BettingOutcomeTeamID
    t.teamid,                                       -- BettingMarketTeamID
    t.[key],                                        -- TeamKey
    bo.payout,                                      -- Payout
    bo.[value],                                     -- Value
    bo.isavailable,                                 -- IsAvailable
    bo.isalternate,                                 -- IsAlternate
    bo.unlistedtime,                                -- UnlistedTime
    bo.created,                                     -- Created
    bm.created,                                     -- BettingMarketCreated
    bo.updated,                                     -- Updated
    bm.updated,                                     -- BettingMarketUpdated
    bo.numberofsportsbooks,                         -- NumberOfSportsbooks
    bo.sportsbookdescription1,                      -- SportsbookDescription1
    bo.sportsbookdescription2,                      -- SportsbookDescription2
    bo.sportsbookdescription3,                      -- SportsbookDescription3
    bo.participant,                                 -- Participant
    bo.bettingsportsbookmarketid,                   -- BettingSportsbookMarketID
    bo.consensussamplesize,                         -- ConsensusSampleSize
    NULL,                                           -- ResultValue (TODO: Update if source is known)
    bo.sportsbookcreated,                           -- SportsbookCreated
    bo.sportsbookupdated,                           -- SportsbookUpdated
    bo.isinplay,                                    -- IsInPlay
    NULL,                                           -- ResultedTime (TODO: Update if source is known)
    bo.sportsbookoutcomeid,                         -- SportsbookOutcomeID
    s.NAME,                                         -- SportsbookName
    1,                                              -- IsArchived
    @DateArchived,                                  -- DateArchived
    @BatchId                                        -- BatchId
FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo
    INNER JOIN [SoccerProd].[dbo].[BettingMarket] bm
        ON bm.bettingmarketid = bo.bettingmarketid
    INNER JOIN [SoccerProd].[dbo].[BettingEvent] be
        ON be.bettingeventid = bm.bettingeventid
    LEFT OUTER JOIN [SoccerProd].[dbo].[Team] t
        ON t.teamid = bm.teamid
    LEFT OUTER JOIN [SoccerProd].[dbo].[Player] p
        ON p.playerid = bm.playerid
    LEFT OUTER JOIN [SoccerProd].[dbo].[BettingOutcomeType] bot
        ON bot.bettingoutcometypeid = bo.bettingoutcometypeid
    LEFT OUTER JOIN [SoccerProd].[dbo].[BettingResultType] brt
        ON brt.bettingresulttypeid = bo.bettingresulttypeid
    INNER JOIN [SoccerProd].[dbo].[BettingBetType] bbt
        ON bbt.bettingbettypeid = bm.bettingbettypeid
    INNER JOIN [SoccerProd].[dbo].[BettingEventType] bet
        ON bet.bettingeventtypeid = be.bettingeventtypeid
    INNER JOIN [SoccerProd].[dbo].[BettingMarketType] bmt
        ON bmt.bettingmarkettypeid = bm.bettingmarkettypeid
    INNER JOIN [SoccerProd].[dbo].[BettingPeriodType] bpt
        ON bpt.bettingperiodtypeid = bm.bettingperiodtypeid
    INNER JOIN [SoccerProd].[dbo].[SportsBook] s
        ON s.sportsbookid = bo.sportsbookid
-- Optional: Add WHERE clause to filter data
-- WHERE bo.created >= '2025-01-01'  -- Example: Only recent data
-- AND bo.BettingOutcomeId NOT IN (SELECT BettingOutcomeID FROM [dbo].[BettingOutcomeDW])  -- Avoid duplicates

-- Get row count
SET @RowsInserted = @@ROWCOUNT;

-- Display results
SELECT
    @RowsInserted AS RowsInserted,
    @BatchId AS BatchId,
    @DateArchived AS DateArchived;

PRINT 'Data transfer completed successfully.';
PRINT 'Rows inserted: ' + CAST(@RowsInserted AS VARCHAR(10));

/***********************************************************************************************
 * RECOMMENDATIONS FOR PRODUCTION USE:
 *
 * 1. ADD ERROR HANDLING:
 *    - Wrap in TRY...CATCH block
 *    - Log errors to an audit table
 *
 * 2. ADD DUPLICATE PREVENTION:
 *    - Use WHERE NOT EXISTS or LEFT JOIN...WHERE NULL to avoid duplicates
 *    - The table has a unique constraint on BettingOutcomeID
 *
 * 3. BATCH PROCESSING:
 *    - For large datasets, process in batches
 *    - Update @BatchId for each run (use sequence or audit table)
 *
 * 4. PERFORMANCE OPTIMIZATION:
 *    - Add indexes on source table join columns
 *    - Consider using NOLOCK hint for read-only source data
 *    - Monitor execution plan
 *
 * 5. DATA VALIDATION:
 *    - Add validation checks before/after insert
 *    - Compare row counts between source and destination
 *
 * 6. MISSING COLUMNS:
 *    - ResultValue: Determine source field or calculation
 *    - ResultedTime: Determine source field or use NULL
 ***********************************************************************************************/
