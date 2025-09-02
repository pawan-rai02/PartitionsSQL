/*=====================================================
 STEP 1: CREATE PARTITION FUNCTION
=====================================================*/

-- Partitioning data by YEAR boundaries (range LEFT means boundary value is included in left partition)
CREATE PARTITION FUNCTION PartitionByYear (DATE)
AS RANGE LEFT FOR VALUES ('2023-12-31', '2024-12-31', '2025-12-31');



--  Check partition function details
SELECT 
    name,                   -- Partition function name
    function_id,            -- Internal function id
    type,                   -- Type (RANGE)
    type_desc,              -- Description (RANGE LEFT / RIGHT)
    boundary_value_on_right -- Indicates if boundaries are RIGHT-aligned
FROM sys.partition_functions;




/*=====================================================
 STEP 2: CREATE FILEGROUPS
=====================================================*/

-- Creating one filegroup per year (2023–2026)
ALTER DATABASE SalesDB ADD FILEGROUP FG_2023;
ALTER DATABASE SalesDB ADD FILEGROUP FG_2024;
ALTER DATABASE SalesDB ADD FILEGROUP FG_2025;
ALTER DATABASE SalesDB ADD FILEGROUP FG_2026;



--  List all existing filegroups (Type = FG means regular filegroup)
SELECT *
FROM sys.filegroups
WHERE type = 'FG';




/*=====================================================
 STEP 3: ADD SECONDARY DATA FILES (.NDF) TO FILEGROUPS
=====================================================*/

-- Each filegroup is assigned its own physical .ndf file
-- NOTE: File paths must exist and SQL Server service must have permission to write here

-- File for 2023
ALTER DATABASE SalesDB ADD FILE
(
    NAME     = P_2023,  -- Logical file name
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL16.SQLEXPRESS\MSSQL\DATA\P_2023.ndf'
) TO FILEGROUP FG_2023;

-- File for 2024
ALTER DATABASE SalesDB ADD FILE
(
    NAME     = P_2024,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL16.SQLEXPRESS\MSSQL\DATA\P_2024.ndf'
) TO FILEGROUP FG_2024;

-- File for 2025
ALTER DATABASE SalesDB ADD FILE
(
    NAME     = P_2025,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL16.SQLEXPRESS\MSSQL\DATA\P_2025.ndf'
) TO FILEGROUP FG_2025;

-- File for 2026
ALTER DATABASE SalesDB ADD FILE
(
    NAME     = P_2026,
    FILENAME = 'C:\Program Files\Microsoft SQL Server\MSSQL16.SQLEXPRESS\MSSQL\DATA\P_2026.ndf'
) TO FILEGROUP FG_2026;



/*=====================================================
 VERIFY FILEGROUPS & FILES
=====================================================*/

--  Check all filegroups and their corresponding .ndf files
SELECT
    fg.name              AS fileGroupName,      -- Filegroup name (FG_2023, FG_2024…)
    mf.name              AS logicalFileName,    -- Logical file name (P_2023…)
    mf.physical_name     AS physicalFilePath,   -- Actual .ndf path on disk
    mf.size / 128        AS sizeInMB            -- File size in MB (size stored in 8KB pages)
FROM
    sys.filegroups fg
JOIN 
    sys.master_files mf 
    ON fg.data_space_id = mf.data_space_id
WHERE 
    mf.database_id = DB_ID('SalesDB');





/*=====================================================
 STEP 4:CREATE PARTITION SCHEME
=====================================================*/

CREATE PARTITION SCHEME SchemePartitionByYear
AS PARTITION PartitionByYear
TO (FG_2023, FG_2024, FG_2025, FG_2026)


/*=====================================================
 LIST ALL PARTITION SCHEMES
=====================================================*/

SELECT 
    ps.name                  AS PartitionSchemeName,  -- Name of the partition scheme
    ps.function_id           AS FunctionID,           -- Partition function linked to scheme
    pf.name                  AS PartitionFunctionName,-- Partition function name
    ds.name                  AS FileGroupName,        -- Filegroup mapped to partition
    psf.destination_id       AS PartitionNumber       -- Partition order
FROM sys.partition_schemes ps
JOIN sys.partition_functions pf 
    ON ps.function_id = pf.function_id
JOIN sys.destination_data_spaces psf 
    ON ps.data_space_id = psf.partition_scheme_id
JOIN sys.data_spaces ds 
    ON psf.data_space_id = ds.data_space_id
ORDER BY ps.name, psf.destination_id;







/*=====================================================
 STEP 5:CREATE PARTITION TABLE
=====================================================*/
CREATE TABLE Sales.Orders_Partitioned
(
    OrderId INT,
    OrderDate DATE,
    Sales INT
) ON SchemePartitionByYear (OrderDate)





/*=====================================================
 STEP 6: Insert Data into Partitioned Table
=====================================================*/
INSERT INTO Sales.Orders_Partitioned VALUES (1, '2023-05-15', 100);

INSERT INTO Sales.Orders_Partitioned VALUES (2, '2025-05-15', 1000);


SELECT * FROM Sales.Orders_Partitioned




/*=====================================================
 CHECK PARTITION NUMBER, FILEGROUP, AND ROW COUNT
   for Sales.Orders_Partitioned
=====================================================*/

SELECT  
    p.partition_number,                       
    f.name        AS FileGroupName,          
    p.rows        AS RowCount               
FROM sys.partitions p
JOIN sys.destination_data_spaces dds on p.partition_number = dds.destination_id
join sys.filegroups f on dds.data_space_id = f.data_space_id
where object_name(p.object_id) = 'Orders_Partitioned';



