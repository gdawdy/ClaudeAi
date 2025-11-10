/***********************************************************************************************
 * Stored Procedure: usp_LoadBettingOutcomeDW (Batch Processing Version)
 * Purpose: ETL process to load data from SoccerProd.BettingOutcomeArchive
 *          to Soccer_dw_nightly.BettingOutcomeDW with batch processing
 *
 * Parameters:
 *   @DaysBack INT - Number of days to look back for incremental load (NULL = full load)
 *   @BatchSize INT - Number of records to process per batch (default 10000)
 *   @Debug BIT - If 1, returns additional debug information
 *
 * Features:
 *   - Processes records in configurable batch sizes
 *   - Fully rerunnable - skips already processed records
 *   - Progress tracking and logging
 *   - Can be interrupted and resumed safely
 *
 * Usage:
 *   -- Full load with default batch size (10,000)
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 10000, @Debug = 1;
 *
 *   -- Incremental load (last 7 days) with larger batches
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = 7, @BatchSize = 50000, @Debug = 0;
 *
 *   -- Resume interrupted load (reruns are safe)
 *   EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 10000, @Debug = 0;
 ***********************************************************************************************/

USE [Soccer_dw_nightly]
GO

IF OBJECT_ID('dbo.usp_LoadBettingOutcomeDW', 'P') IS NOT NULL
    DROP PROCEDURE dbo.usp_LoadBettingOutcomeDW;
GO

CREATE PROCEDURE dbo.usp_LoadBettingOutcomeDW
    @DaysBack INT = NULL,           -- Number of days to look back (NULL = full load)
    @BatchSize INT = 10000,         -- Batch size for processing (default 10,000 records)
    @Debug BIT = 0                  -- Debug mode flag
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @BatchId BIGINT;
    DECLARE @DateArchived DATETIME = GETDATE();
    DECLARE @TotalRowsInserted INT = 0;
    DECLARE @BatchRowsInserted INT = 0;
    DECLARE @SourceRowCount INT = 0;
    DECLARE @RemainingRows INT = 0;
    DECLARE @BatchNumber INT = 0;
    DECLARE @ErrorMessage NVARCHAR(4000);
    DECLARE @ErrorSeverity INT;
    DECLARE @ErrorState INT;
    DECLARE @StartTime DATETIME = GETDATE();
    DECLARE @BatchStartTime DATETIME;
    DECLARE @EndTime DATETIME;
    DECLARE @Duration INT;
    DECLARE @LoadType VARCHAR(20);
    DECLARE @DateFilter DATETIME;
    DECLARE @MaxIterations INT = 10000;  -- Safety limit to prevent infinite loops
    DECLARE @CurrentIteration INT = 0;

    -- Validate batch size
    IF @BatchSize <= 0 OR @BatchSize > 1000000
    BEGIN
        RAISERROR('Batch size must be between 1 and 1,000,000', 16, 1);
        RETURN;
    END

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
        PRINT 'BettingOutcome DW Load Process (BATCH MODE)';
        PRINT '========================================';
        PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
        PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
        PRINT 'Load Type: ' + @LoadType;
        PRINT 'Batch Size: ' + CAST(@BatchSize AS VARCHAR(10)) + ' records per batch';
        IF @LoadType = 'INCREMENTAL'
            PRINT 'Date Filter: Records created on or after ' + CONVERT(VARCHAR(30), @DateFilter, 120);
        PRINT 'Debug Mode: ' + CASE WHEN @Debug = 1 THEN 'ON' ELSE 'OFF' END;
        PRINT '========================================';
        PRINT '';

        -- Get total source row count for validation
        SELECT @SourceRowCount = COUNT(DISTINCT bo.BettingOutcomeId)
        FROM [SoccerProd].[dbo].[BettingOutcomeArchive] bo WITH (NOLOCK)
            LEFT OUTER JOIN [dbo].[BettingOutcomeDW] existing
                ON existing.BettingOutcomeID = bo.BettingOutcomeId
        WHERE existing.BettingOutcomeID IS NULL
            AND bo.created >= @DateFilter;

        PRINT 'Total source records to process: ' + CAST(@SourceRowCount AS VARCHAR(10));

        IF @SourceRowCount = 0
        BEGIN
            PRINT 'No records to process. All records are already in the data warehouse.';
            PRINT 'Process completed successfully.';

            -- Return summary
            SELECT
                @BatchId AS BatchId,
                @LoadType AS LoadType,
                @DaysBack AS DaysBack,
                @DateFilter AS DateFilterApplied,
                @BatchSize AS BatchSize,
                0 AS BatchesProcessed,
                @SourceRowCount AS SourceRecords,
                0 AS TotalRowsInserted,
                @StartTime AS StartTime,
                GETDATE() AS EndTime,
                0 AS DurationSeconds,
                'SUCCESS - NO DATA' AS Status,
                NULL AS ErrorMessage;
            RETURN;
        END

        PRINT 'Beginning batch processing...';
        PRINT '';

        SET @RemainingRows = @SourceRowCount;

        -- Process in batches until no more records
        WHILE @RemainingRows > 0 AND @CurrentIteration < @MaxIterations
        BEGIN
            SET @CurrentIteration = @CurrentIteration + 1;
            SET @BatchNumber = @BatchNumber + 1;
            SET @BatchStartTime = GETDATE();

            PRINT '----------------------------------------';
            PRINT 'Processing Batch #' + CAST(@BatchNumber AS VARCHAR(10));
            PRINT 'Expected records in batch: ' + CAST(CASE WHEN @RemainingRows > @BatchSize THEN @BatchSize ELSE @RemainingRows END AS VARCHAR(10));

            -- Insert next batch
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
            SELECT TOP (@BatchSize)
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
            WHERE existing.BettingOutcomeID IS NULL  -- Prevent duplicates (makes it rerunnable)
                AND bo.created >= @DateFilter
            ORDER BY bo.BettingOutcomeId;  -- Consistent ordering for batch processing

            SET @BatchRowsInserted = @@ROWCOUNT;
            SET @TotalRowsInserted = @TotalRowsInserted + @BatchRowsInserted;

            PRINT 'Batch #' + CAST(@BatchNumber AS VARCHAR(10)) + ' completed: ' + CAST(@BatchRowsInserted AS VARCHAR(10)) + ' rows inserted';
            PRINT 'Batch duration: ' + CAST(DATEDIFF(SECOND, @BatchStartTime, GETDATE()) AS VARCHAR(10)) + ' seconds';
            PRINT 'Total rows inserted so far: ' + CAST(@TotalRowsInserted AS VARCHAR(10)) + ' of ' + CAST(@SourceRowCount AS VARCHAR(10));

            -- Update remaining count
            SET @RemainingRows = @RemainingRows - @BatchRowsInserted;

            -- If batch inserted 0 rows, we're done
            IF @BatchRowsInserted = 0
            BEGIN
                PRINT 'No more records to process.';
                BREAK;
            END

            IF @Debug = 1
            BEGIN
                PRINT 'Estimated remaining records: ' + CAST(@RemainingRows AS VARCHAR(10));
            END

            PRINT '';
        END

        -- Check if we hit the safety limit
        IF @CurrentIteration >= @MaxIterations
        BEGIN
            PRINT 'WARNING: Maximum iteration limit reached. Process may be incomplete.';
            PRINT 'Please investigate and rerun if necessary.';
        END

        SET @EndTime = GETDATE();
        SET @Duration = DATEDIFF(SECOND, @StartTime, @EndTime);

        -- Log completion
        PRINT '';
        PRINT '========================================';
        PRINT 'Process Completed Successfully';
        PRINT '========================================';
        PRINT 'Total Batches Processed: ' + CAST(@BatchNumber AS VARCHAR(10));
        PRINT 'Total Rows Inserted: ' + CAST(@TotalRowsInserted AS VARCHAR(10));
        PRINT 'Source Records Available: ' + CAST(@SourceRowCount AS VARCHAR(10));
        PRINT 'Batch ID: ' + CAST(@BatchId AS VARCHAR(10));
        PRINT 'Start Time: ' + CONVERT(VARCHAR(30), @StartTime, 120);
        PRINT 'End Time: ' + CONVERT(VARCHAR(30), @EndTime, 120);
        PRINT 'Total Duration: ' + CAST(@Duration AS VARCHAR(10)) + ' seconds';
        IF @Duration > 0 AND @TotalRowsInserted > 0
            PRINT 'Average Rate: ' + CAST(@TotalRowsInserted / @Duration AS VARCHAR(10)) + ' rows/second';
        PRINT '========================================';

        -- Return summary result set
        SELECT
            @BatchId AS BatchId,
            @LoadType AS LoadType,
            @DaysBack AS DaysBack,
            @DateFilter AS DateFilterApplied,
            @BatchSize AS BatchSize,
            @BatchNumber AS BatchesProcessed,
            @SourceRowCount AS SourceRecords,
            @TotalRowsInserted AS TotalRowsInserted,
            @StartTime AS StartTime,
            @EndTime AS EndTime,
            @Duration AS DurationSeconds,
            CASE WHEN @Duration > 0 THEN @TotalRowsInserted / @Duration ELSE 0 END AS AvgRowsPerSecond,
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
        PRINT 'Batches Completed Before Error: ' + CAST(@BatchNumber AS VARCHAR(10));
        PRINT 'Rows Inserted Before Error: ' + CAST(@TotalRowsInserted AS VARCHAR(10));
        PRINT '';
        PRINT 'NOTE: This procedure is rerunnable. Simply execute again to continue processing.';
        PRINT '========================================';

        -- Return error result set
        SELECT
            @BatchId AS BatchId,
            @LoadType AS LoadType,
            @DaysBack AS DaysBack,
            @DateFilter AS DateFilterApplied,
            @BatchSize AS BatchSize,
            @BatchNumber AS BatchesProcessed,
            @SourceRowCount AS SourceRecords,
            @TotalRowsInserted AS TotalRowsInserted,
            @StartTime AS StartTime,
            GETDATE() AS EndTime,
            DATEDIFF(SECOND, @StartTime, GETDATE()) AS DurationSeconds,
            0 AS AvgRowsPerSecond,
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

PRINT 'Stored procedure usp_LoadBettingOutcomeDW (Batch Processing) created successfully.';
GO

/***********************************************************************************************
 * EXAMPLE USAGE:
 ***********************************************************************************************/

-- Full load with small batches (testing)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 1000, @Debug = 1;

-- Full load with optimal batch size
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 10000, @Debug = 0;

-- Incremental load (last 7 days)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = 7, @BatchSize = 50000, @Debug = 0;

-- Daily incremental (last 1 day)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = 1, @BatchSize = 10000, @Debug = 0;

-- Resume interrupted load (safe to rerun)
-- EXEC usp_LoadBettingOutcomeDW @DaysBack = NULL, @BatchSize = 10000, @Debug = 0;

/***********************************************************************************************
 * BATCH SIZE RECOMMENDATIONS:
 *
 * - Small datasets (< 100k records): @BatchSize = 10000
 * - Medium datasets (100k - 1M records): @BatchSize = 50000
 * - Large datasets (> 1M records): @BatchSize = 100000
 *
 * Factors affecting optimal batch size:
 * - Available memory
 * - Network speed (if databases are on different servers)
 * - Transaction log size
 * - Concurrent database activity
 *
 * Start with 10,000 and adjust based on performance monitoring.
 ***********************************************************************************************/

/***********************************************************************************************
 * SQL SERVER AGENT JOB SETUP:
 *
 * 1. Create a new SQL Server Agent Job
 * 2. Add a T-SQL job step with:
 *    EXEC [Soccer_dw_nightly].[dbo].[usp_LoadBettingOutcomeDW]
 *        @DaysBack = 1,       -- Daily incremental
 *        @BatchSize = 10000,  -- Process 10k records per batch
 *        @Debug = 0;
 * 3. Schedule to run daily (e.g., 2:00 AM)
 * 4. Set reasonable timeout (e.g., 2 hours for large loads)
 * 5. Configure notifications for job failure
 * 6. If job fails or is interrupted, simply rerun - it's safe to rerun!
 ***********************************************************************************************/
