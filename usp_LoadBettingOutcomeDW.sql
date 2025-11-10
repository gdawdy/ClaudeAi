/***********************************************************************************************
 * Stored Procedure: usp_LoadBettingOutcomeDW
 * Purpose: ETL process to load data from SoccerProd.BettingOutcomeArchive
 *          to Soccer_dw_nightly.BettingOutcomeDW
 *
 * Parameters:
 *   @DaysBack INT - Number of days to look back for incremental load (NULL = full load)
 *   @Debug BIT - If 1, returns additional debug information
 *
 * Usage:
 *   -- Full load (first run)
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @Debug = 0;
 *
 *   -- Incremental load (last 7 days)
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = 7, @Debug = 0;
 *
 *   -- Debug mode
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = 1, @Debug = 1;
 ***********************************************************************************************/

USE [Soccer_dw_nightly]
GO

IF OBJECT_ID('dbo.usp_LoadBettingOutcomeDW', 'P') IS NOT NULL
    DROP PROCEDURE dbo.usp_LoadBettingOutcomeDW;
GO

CREATE PROCEDURE dbo.usp_LoadBettingOutcomeDW
    @DaysBack INT = NULL,           -- Number of days to look back (NULL = full load)
    @Debug BIT = 0                  -- Debug mode flag
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @BatchId BIGINT;
    DECLARE @DateArchived DATETIME = GETDATE();
    DECLARE @RowsInserted INT = 0;
    DECLARE @SourceRowCount INT = 0;
    DECLARE @ErrorMessage NVARCHAR(4000);
    DECLARE @ErrorSeverity INT;
    DECLARE @ErrorState INT;
    DECLARE @StartTime DATETIME = GETDATE();
    DECLARE @EndTime DATETIME;
    DECLARE @Duration INT;
    DECLARE @LoadType VARCHAR(20);
    DECLARE @DateFilter DATETIME;

    -- Determine load type
    IF @DaysBack IS NULL
    BEGIN
        SET @LoadType = 'FULL';
        SET @DateFilter = '1900-01-01';
    END
    ELSE
    BEGIN
        SET @LoadType = 'INCREMENTAL';
        SET @DateFilter = DATEADD(DAY, -@DaysBack, GETDATE());
    END

    BEGIN TRY
        -- Generate new BatchId
        SELECT @BatchId = ISNULL(MAX(BatchId), 0) + 1
        FROM [dbo].[BettingOutcomeDW];

        -- Log start
        PRINT '========================================';
        PRINT 'BettingOutcome DW Load Process';
        PRINT '========================================';
        PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
        PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
        PRINT 'Load Type: ' + @LoadType;
        IF @LoadType = 'INCREMENTAL'
            PRINT 'Date Filter: Records created on or after ' + CONVERT(VARCHAR(30), @DateFilter, 120);
        PRINT 'Debug Mode: ' + CASE WHEN @Debug = 1 THEN 'ON' ELSE 'OFF' END;
        PRINT '========================================';
        PRINT '';

        -- Get source row count for validation
        IF @Debug = 1
        BEGIN
            SELECT @SourceRowCount = COUNT(DISTINCT bo.BettingOutcomeId)
            FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo WITH (NOLOCK)
                LEFT OUTER JOIN [dbo].[BettingOutcomeDW] existing
                    ON existing.BettingOutcomeID = bo.BettingOutcomeId
            WHERE existing.BettingOutcomeID IS NULL
                AND bo.created >= @DateFilter;

            PRINT 'Source records to process: ' + CAST(@SourceRowCount AS VARCHAR(10));
            PRINT '';
        END

        -- Perform the ETL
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
            ppt.NAME,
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
            NULL,                       -- ResultValue (TODO: Map if source available)
            bo.sportsbookcreated,
            bo.sportsbookupdated,
            bo.isinplay,
            NULL,                       -- ResultedTime (TODO: Map if source available)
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
        WHERE existing.BettingOutcomeID IS NULL  -- Prevent duplicates
            AND bo.created >= @DateFilter;        -- Apply date filter

        SET @RowsInserted = @@ROWCOUNT;
        SET @EndTime = GETDATE();
        SET @Duration = DATEDIFF(SECOND, @StartTime, @EndTime);

        -- Log completion
        PRINT '';
        PRINT '========================================';
        PRINT 'Process Completed Successfully';
        PRINT '========================================';
        IF @Debug = 1 AND @SourceRowCount > 0
            PRINT 'Source Records: ' + CAST(@SourceRowCount AS VARCHAR(10));
        PRINT 'Rows Inserted: ' + CAST(@RowsInserted AS VARCHAR(10));
        PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
        PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
        PRINT 'End Time: ' + CONVERT(VARCHAR(30), @EndTime, 120);
        PRINT 'Duration: ' + CAST(@Duration AS VARCHAR(10)) + ' seconds';
        PRINT '========================================';

        -- Return summary result set
        SELECT
            @BatchId AS BatchId,
            @LoadType AS LoadType,
            @DaysBack AS DaysBack,
            @DateFilter AS DateFilterApplied,
            @SourceRowCount AS SourceRecords,
            @RowsInserted AS RowsInserted,
            @StartTime AS StartTime,
            @EndTime AS EndTime,
            @Duration AS DurationSeconds,
            'SUCCESS' AS Status,
            NULL AS ErrorMessage;

    END TRY
    BEGIN CATCH
        SET @ErrorMessage = ERROR_MESSAGE();
        SET @ErrorSeverity = ERROR_SEVERITY();
        SET @ErrorState = ERROR_STATE();

        -- Log error
        PRINT '';
        PRINT '========================================';
        PRINT 'ERROR OCCURRED';
        PRINT '========================================';
        PRINT 'Error Message: ' + @ErrorMessage;
        PRINT 'Error Severity: ' + CAST(@ErrorSeverity AS VARCHAR(10));
        PRINT 'Error State: ' + CAST(@ErrorState AS VARCHAR(10));
        PRINT 'Batch ID: ' + CAST(ISNULL(@BatchId, 0) AS VARCHAR(10));
        PRINT '========================================';

        -- Return error result set
        SELECT
            @BatchId AS BatchId,
            @LoadType AS LoadType,
            @DaysBack AS DaysBack,
            @DateFilter AS DateFilterApplied,
            0 AS SourceRecords,
            0 AS RowsInserted,
            @StartTime AS StartTime,
            GETDATE() AS EndTime,
            0 AS DurationSeconds,
            'FAILED' AS Status,
            @ErrorMessage AS ErrorMessage;

        -- Re-throw error
        RAISERROR(@ErrorMessage, @ErrorSeverity, @ErrorState);
    END CATCH

    SET NOCOUNT OFF;
END
GO

-- Grant execute permissions (adjust as needed for your environment)
-- GRANT EXECUTE ON dbo.usp_LoadBettingOutcomeDW TO [YourETLUser];

PRINT 'Stored procedure usp_LoadBettingOutcomeDW created successfully.';
GO

/***********************************************************************************************
 * EXAMPLE USAGE:
 ***********************************************************************************************/

-- Full load (use for initial load)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @Debug = 1;

-- Incremental load (last 7 days)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = 7, @Debug = 0;

-- Daily incremental (last 1 day)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = 1, @Debug = 0;

-- Weekly incremental (last 7 days with debug)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = 7, @Debug = 1;

/***********************************************************************************************
 * SQL SERVER AGENT JOB SETUP:
 *
 * 1. Create a new SQL Server Agent Job
 * 2. Add a T-SQL job step with:
 *    EXEC [Soccer_dw_nightly].[dbo].[usp_LoadBettingOutcomeDW]
 *        @DaysBack = 1,  -- Daily incremental
 *        @Debug = 0;
 * 3. Schedule to run daily (e.g., 2:00 AM)
 * 4. Configure notifications for job failure
 ***********************************************************************************************/
