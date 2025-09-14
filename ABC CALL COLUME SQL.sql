DROP TABLE IF EXISTS CALL;

CREATE TABLE CALL(
"Agent_Name" VARCHAR(50),
"Agent_ID" VARCHAR(20),
"Customer_Phone_No" VARCHAR(20), 
"Queue_Time_Secs" INTEGER,
"Date_Time" VARCHAR(20),
"Time" INTEGER,
"Time_Bucket" VARCHAR(20),
"Duration" VARCHAR(20),
"Call_Seconds" FLOAT,
"Call_Status" VARCHAR(20),
"Wrapped_By" VARCHAR(20),
"Ringing" VARCHAR(10),
"IVR_Duration" VARCHAR(20)

);

SELECT * FROM CALL;

COPY public.call (
    "Agent_Name", "Agent_ID", "Customer_Phone_No", "Queue_Time_Secs",
    "Date_Time", "Time", "Time_Bucket", "Duration", "Call_Seconds",
    "Call_Status", "Wrapped_By", "Ringing", "IVR_Duration"
)
FROM 'C:\\Users\\Admin\\Downloads\\Call_Volume_Trend_Analysis_Project_9.csv'
DELIMITER ','
CSV HEADER
ENCODING 'UTF8'
QUOTE '"';

SELECT COUNT(*) FROM CALL;

-- =====================================================
-- QUESTION 1: What is the average call duration for each time slot?
-- =====================================================

SELECT "Time_Bucket",
COUNT (*) as Total_Calls,
COUNT (CASE WHEN "Call_Status"='answered' THEN 1 END) as answered_calls,
ROUND (AVG(CASE WHEN "Call_Status"='answered' 
                THEN CAST("Call_Seconds" AS INTEGER)END), 2) as avg_duration_Seconds,
ROUND (AVG(CASE WHEN "Call_Status"='answered' 
                THEN CAST("Call_Seconds" AS INTEGER)END)/60.0, 2) as avg_duration_minutes
FROM CALL
GROUP BY "Time_Bucket"
ORDER BY "Time_Bucket";


-- =====================================================
-- QUESTION 2: Create a chart showing call volume by time bucket
-- =====================================================

SELECT 
    "Time_Bucket",
    COUNT(*) as total_calls_received,
    COUNT(CASE WHEN "Call_Status" = 'answered' THEN 1 END) as calls_answered,
    COUNT(CASE WHEN "Call_Status" = 'abandon' THEN 1 END) as calls_abandoned,
    ROUND(
        COUNT(CASE WHEN "Call_Status" = 'abandon' THEN 1 END) * 100.0 / COUNT(*), 
        2
    ) as abandon_rate_percent
FROM CALL
GROUP BY "Time_Bucket"
ORDER BY "Time_Bucket";

-- =====================================================
-- QUESTION 3: How many agents do we need to reduce abandon rate to 10%?
-- =====================================================

-- STEP 1: See current situation
SELECT 
    "Time_Bucket",
    COUNT(*) as total_calls,
    COUNT(CASE WHEN "Call_Status" = 'abandon' THEN 1 END) as current_abandoned,
    ROUND(
        COUNT(CASE WHEN "Call_Status" = 'abandon' THEN 1 END) * 100.0 / COUNT(*), 
        1
    ) as current_abandon_rate,
    COUNT(DISTINCT "Agent_ID") as current_agents_working
FROM CALL
WHERE "Agent_ID" != '#N/A'  -- Don't count abandoned calls for agent count
GROUP BY "Time_Bucket"
ORDER BY "Time_Bucket";

-- STEP 2: Calculate required agents
SELECT 
    "Time_Bucket",
    COUNT(*) as total_calls,
    
    ROUND(COUNT(*) * 0.9) as calls_we_need_to_answer,
    
    AVG(CASE WHEN "Call_Status" = 'answered' THEN CAST("Call_Seconds" AS INTEGER) END) as avg_call_time_seconds,
    -- CALCULATION: How many agents needed?
    -- Formula: (Calls to answer × Average call time) ÷ (3600 seconds per hour × 60% agent efficiency)
    CEIL(
        (COUNT(*) * 0.9 * AVG(CASE WHEN "Call_Status" = 'answered' THEN CAST("Call_Seconds" AS INTEGER) END)) 
        / (3600 * 0.6)  -- 3600 = 1 hour, 0.6 = 60% efficiency (agents spend 40% time on breaks/paperwork)
    ) as agents_needed
FROM CALL
GROUP BY "Time_Bucket"
ORDER BY "Time_Bucket";


-- =====================================================
-- QUESTION 4: Night shift planning (30% of day calls)
-- =====================================================

-- STEP 1: Count total day calls
SELECT COUNT(*) as total_day_calls FROM CALL;

-- STEP 2: Estimate night shift needs
SELECT 
    night_hour,
    estimated_calls,
    -- Simple rule: More calls = more agents needed
    CASE 
        WHEN estimated_calls <= 20 THEN 1
        WHEN estimated_calls <= 50 THEN 2
        WHEN estimated_calls <= 80 THEN 3
        ELSE 4
    END as recommended_agents
FROM (
    -- Night call distribution (based on typical call center patterns)
    SELECT '21-22' as night_hour, ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.08) as estimated_calls  -- 8% of night calls
    UNION ALL
    SELECT '22-23', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.12)  -- 12% of night calls
    UNION ALL
    SELECT '23-00', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.15)  -- 15% of night calls (peak)
    UNION ALL
    SELECT '00-01', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.10)  -- 10% of night calls
    UNION ALL
    SELECT '01-02', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.08)  -- 8% of night calls
    UNION ALL
    SELECT '02-03', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.06)  -- 6% of night calls (lowest)
    UNION ALL
    SELECT '03-04', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.05)  -- 5% of night calls
    UNION ALL
    SELECT '04-05', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.06)  -- 6% of night calls
    UNION ALL
    SELECT '05-06', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.08)  -- 8% of night calls
    UNION ALL
    SELECT '06-07', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.10)  -- 10% of night calls
    UNION ALL
    SELECT '07-08', ROUND((SELECT COUNT(*) FROM call) * 0.30 * 0.12)  -- 12% of night calls
) night_distribution
ORDER BY night_hour;


 --"How are our agents performing? Who handles the most calls?"--

SELECT 
    "Agent_Name",
    "Agent_ID",
    COUNT(*) as total_calls_handled,
    COUNT(CASE WHEN "Call_Status" = 'answered' THEN 1 END) as calls_answered,
    
    ROUND(AVG(CASE WHEN "Call_Status" = 'answered' THEN CAST("Call_Seconds" AS INTEGER) END), 2) as avg_call_duration_seconds,
    
    SUM(CASE WHEN "Call_Status" = 'answered' THEN CAST("Call_Seconds" AS INTEGER) ELSE 0 END) as total_talk_time_seconds,
    
    ROUND(
        SUM(CASE WHEN "Call_Status" = 'answered' THEN CAST("Call_Seconds" AS INTEGER) ELSE 0 END) / 3600.0, 
        2
    ) as total_talk_time_hours
FROM call
WHERE "Agent_Name" != '#N/A'  
GROUP BY "Agent_Name", "Agent_ID"
ORDER BY total_calls_handled DESC;  




