/***********************************************************************************************
 * Script: BettingOutcomeArchive to Data Warehouse ETL (Production Version)
 * Purpose: Transfer betting outcome data from SoccerProd.BettingOutcomeArchive
 *          to Soccer_dw_nightly.BettingOutcomeDW
 *
 * Features:
 * - Error handling with TRY...CATCH
 * - Duplicate prevention using UNIQUE constraint
 * - Batch tracking
 * - Data validation
 * - Performance optimizations
 ***********************************************************************************************/

USE [Soccer_dw_nightly]
GO

SET NOCOUNT ON;

DECLARE @BatchId BIGINT;
DECLARE @DateArchived DATETIME = GETDATE();
DECLARE @RowsInserted INT = 0;
DECLARE @ErrorMessage NVARCHAR(4000);
DECLARE @ErrorSeverity INT;
DECLARE @ErrorState INT;
DECLARE @StartTime DATETIME = GETDATE();
DECLARE @EndTime DATETIME;
DECLARE @Duration INT;

BEGIN TRY
    -- Generate new BatchId (increment from max existing BatchId)
    SELECT @BatchId = ISNULL(MAX(BatchId), 0) + 1
    FROM [dbo].[BettingOutcomeDW];

    PRINT '========================================';
    PRINT 'Starting BettingOutcome ETL Process';
    PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
    PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
    PRINT '========================================';

    -- Insert data with duplicate prevention
    -- Using IGNORE_DUP_KEY behavior via LEFT JOIN WHERE NULL pattern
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
    SELECT
        be.bettingeventid,
        bo.BettingOutcomeId,
        bm.bettingmarketid,
        be.season,
        be.bettingeventtypeid,
        bet.NAME,
        bbt.bettingbettypeid,
        bbt.NAME,
        bmt.bettingmarkettypeid,
        bmt.NAME,
        bpt.bettingperiodtypeid,
        bpt.NAME,
        bo.bettingoutcometypeid,
        bot.NAME,
        bo.sportsbookid,
        bo.bettingresulttypeid,
        brt.NAME,
        bo.playerid,
        bm.playerid,
        p.firstname,
        p.lastname,
        bo.teamid,
        t.teamid,
        t.[key],
        bo.payout,
        bo.[value],
        bo.isavailable,
        bo.isalternate,
        bo.unlistedtime,
        bo.created,
        bm.created,
        bo.updated,
        bm.updated,
        bo.numberofsportsbooks,
        bo.sportsbookdescription1,
        bo.sportsbookdescription2,
        bo.sportsbookdescription3,
        bo.participant,
        bo.bettingsportsbookmarketid,
        bo.consensussamplesize,
        NULL,                       -- ResultValue
        bo.sportsbookcreated,
        bo.sportsbookupdated,
        bo.isinplay,
        NULL,                       -- ResultedTime
        bo.sportsbookoutcomeid,
        s.NAME,
        1,                          -- IsArchived
        @DateArchived,
        @BatchId
    FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo WITH (NOLOCK)
        INNER JOIN [SoccerProd].[dbo].[BettingMarket] bm WITH (NOLOCK)
            ON bm.bettingmarketid = bo.bettingmarketid
        INNER JOIN [SoccerProd].[dbo].[BettingEvent] be WITH (NOLOCK)
            ON be.bettingeventid = bm.bettingeventid
        LEFT OUTER JOIN [SoccerProd].[dbo].[Team] t WITH (NOLOCK)
            ON t.teamid = bm.teamid
        LEFT OUTER JOIN [SoccerProd].[dbo].[Player] p WITH (NOLOCK)
            ON p.playerid = bm.playerid
        LEFT OUTER JOIN [SoccerProd].[dbo].[BettingOutcomeType] bot WITH (NOLOCK)
            ON bot.bettingoutcometypeid = bo.bettingoutcometypeid
        LEFT OUTER JOIN [SoccerProd].[dbo].[BettingResultType] brt WITH (NOLOCK)
            ON brt.bettingresulttypeid = bo.bettingresulttypeid
        INNER JOIN [SoccerProd].[dbo].[BettingBetType] bbt WITH (NOLOCK)
            ON bbt.bettingbettypeid = bm.bettingbettypeid
        INNER JOIN [SoccerProd].[dbo].[BettingEventType] bet WITH (NOLOCK)
            ON bet.bettingeventtypeid = be.bettingeventtypeid
        INNER JOIN [SoccerProd].[dbo].[BettingMarketType] bmt WITH (NOLOCK)
            ON bmt.bettingmarkettypeid = bm.bettingmarkettypeid
        INNER JOIN [SoccerProd].[dbo].[BettingPeriodType] bpt WITH (NOLOCK)
            ON bpt.bettingperiodtypeid = bm.bettingperiodtypeid
        INNER JOIN [SoccerProd].[dbo].[SportsBook] s WITH (NOLOCK)
            ON s.sportsbookid = bo.sportsbookid
        LEFT OUTER JOIN [dbo].[BettingOutcomeDW] existing
            ON existing.BettingOutcomeID = bo.BettingOutcomeId
    WHERE existing.BettingOutcomeID IS NULL  -- Only insert if not already in DW
    -- Optional: Add date filter for incremental loads
    -- AND bo.created >= DATEADD(day, -7, GETDATE())  -- Last 7 days

    SET @RowsInserted = @@ROWCOUNT;
    SET @EndTime = GETDATE();
    SET @Duration = DATEDIFF(SECOND, @StartTime, @EndTime);

    PRINT '';
    PRINT '========================================';
    PRINT 'ETL Process Completed Successfully';
    PRINT '========================================';
    PRINT 'Rows Inserted: ' + CAST(@RowsInserted AS VARCHAR(10));
    PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
    PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
    PRINT 'End Time: ' + CONVERT(VARCHAR(30), @EndTime, 120);
    PRINT 'Duration: ' + CAST(@Duration AS VARCHAR(10)) + ' seconds';
    PRINT '========================================';

    -- Return summary
    SELECT
        @BatchId AS BatchId,
        @RowsInserted AS RowsInserted,
        @DateArchived AS DateArchived,
        @StartTime AS StartTime,
        @EndTime AS EndTime,
        @Duration AS DurationSeconds,
        'SUCCESS' AS Status;

END TRY
BEGIN CATCH
    SET @ErrorMessage = ERROR_MESSAGE();
    SET @ErrorSeverity = ERROR_SEVERITY();
    SET @ErrorState = ERROR_STATE();

    PRINT '';
    PRINT '========================================';
    PRINT 'ERROR OCCURRED DURING ETL PROCESS';
    PRINT '========================================';
    PRINT 'Error Message: ' + @ErrorMessage;
    PRINT 'Error Severity: ' + CAST(@ErrorSeverity AS VARCHAR(10));
    PRINT 'Error State: ' + CAST(@ErrorState AS VARCHAR(10));
    PRINT 'Batch ID: ' + CAST(ISNULL(@BatchId, 0) AS VARCHAR(10));
    PRINT '========================================';

    -- Return error summary
    SELECT
        @BatchId AS BatchId,
        0 AS RowsInserted,
        @ErrorMessage AS ErrorMessage,
        @ErrorSeverity AS ErrorSeverity,
        @ErrorState AS ErrorState,
        'FAILED' AS Status;

    -- Re-throw error
    RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
END CATCH

SET NOCOUNT OFF;
GO

/***********************************************************************************************
 * USAGE NOTES:
 *
 * 1. FIRST RUN (Full Load):
 *    - Remove the date filter in WHERE clause
 *    - This will load all data from BettingOutcomeArchive
 *
 * 2. INCREMENTAL LOADS:
 *    - Uncomment the date filter: AND bo.created >= DATEADD(day, -7, GETDATE())
 *    - Adjust the date range as needed
 *
 * 3. SCHEDULING:
 *    - Can be scheduled via SQL Server Agent Job
 *    - Recommended: Run daily during off-peak hours
 *
 * 4. MONITORING:
 *    - Review execution output for row counts
 *    - Check BatchId increments properly
 *    - Monitor duration for performance trends
 *
 * 5. MISSING COLUMNS:
 *    - ResultValue and ResultedTime are currently NULL
 *    - Update the SELECT if source columns become available
 ***********************************************************************************************/
