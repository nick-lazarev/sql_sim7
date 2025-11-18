use AdventureWorks2022
go

if object_id('Reporting.ExecutionLog', 'U') is not null
    drop table Reporting.ExecutionLog;
go

create table Reporting.ExecutionLog (
    LogID int identity(1,1) primary key,
    ProcedureName nvarchar(100),
    ExecutedSQL nvarchar(MAX),
    ExecutionDate datetime default getdate(),
    ErrorMessage nvarchar(4000),
    ExecutedBy nvarchar(100),
    HostName nvarchar(100),
    DurationMS int,
    ParameterValues nvarchar(500),
);
go

if object_id('Reporting.spGetSalesReport', 'P') is not null
    drop procedure Reporting.spGetSalesReport;
go

create procedure Reporting.spGetSalesReport
    @TerritoryName nvarchar(50) = null,
    @SalesPersonName nvarchar(50) = null,
    @ProductCategoryName nvarchar(50) = null,
    @StartDate date = null,
    @EndDate date = null
as
begin
    set nocount on;
    DECLARE @ExecutionStartTime DATETIME2 = SYSDATETIME();
    DECLARE @ExecutionEndTime DATETIME2 = null;
    
    BEGIN TRY

    set @TerritoryName = trim(@TerritoryName);
    set @SalesPersonName = trim(@SalesPersonName);
    set @ProductCategoryName = trim(@ProductCategoryName);

    if ((@TerritoryName is null or @TerritoryName = '')
        and (@SalesPersonName is null or @SalesPersonName = '')
        and (@ProductCategoryName is null or @ProductCategoryName = '')
        and @StartDate is null
        and @EndDate is null
        )
    begin
		;throw 50001, 'Empty parameters list', 1;
    end
    
    DECLARE @SQL NVARCHAR(MAX) = N'
        SELECT ST.Name AS Territory,
               P.FirstName + '' '' + P.LastName AS SalesPerson,
               PC.Name as ProductCategoryName,
               SOH.OrderDate as OrderDate
        FROM Sales.SalesOrderHeader SOH
        INNER JOIN Sales.SalesTerritory ST ON SOH.TerritoryID = ST.TerritoryID
        INNER JOIN Sales.SalesPerson SP ON SOH.SalesPersonID = SP.BusinessEntityID
        INNER JOIN Person.Person P ON SP.BusinessEntityID = P.BusinessEntityID
        INNER JOIN Sales.SalesOrderDetail SOD ON SOD.SalesOrderID = SOH.SalesOrderID
        INNER JOIN Production.Product Product ON Product.ProductID = SOD.ProductID
        INNER JOIN Production.ProductSubcategory PS ON PS.ProductSubcategoryID = Product.ProductSubcategoryID
        INNER JOIN Production.ProductCategory PC ON PC.ProductCategoryID = PS.ProductCategoryID
        WHERE 1=1';
 
    IF @TerritoryName is not null and @TerritoryName <> ''
    begin
        SET @SQL += N' AND ST.Name = @TerritoryName';
    end;

    IF @SalesPersonName is not null and @SalesPersonName <> ''
    begin
         SET @SQL += N' AND (P.FirstName + '' '' + P.LastName) like ''%'' + @SalesPersonName + ''%'' ';
    end;

    IF @ProductCategoryName is not null and @ProductCategoryName <> ''
    begin
         SET @SQL += N' AND PC.Name like ''%'' + @ProductCategoryName + ''%'' ';
    end;

    IF @StartDate IS NOT NULL
    begin
         SET @SQL += N' AND SOH.OrderDate >= @StartDate';
    end;

    IF @EndDate IS NOT NULL
    begin
         SET @SQL += N' AND SOH.OrderDate <= @EndDate';
    end;
        EXEC sp_executesql
            @SQL,
            N'
                @TerritoryName NVARCHAR(50),
                @SalesPersonName NVARCHAR(50),
                @ProductCategoryName NVARCHAR(50),
                @StartDate DATE,
                @EndDate DATE
             ',
                @TerritoryName,
                @SalesPersonName,
                @ProductCategoryName,
                @StartDate = @StartDate,
                @EndDate = @EndDate;

        exec Reporting.spAudit
            @ProcedureName = 'Reporting.spRejectedInputTest',
            @Status = 'secure',
            @StartTime = @ExecutionStartTime,
            @EndTime = @ExecutionEndTime
    END TRY
    BEGIN CATCH
        set @ExecutionEndTime DATETIME2 = SYSDATETIME();

        INSERT INTO Reporting.ExecutionLog (
            ProcedureName,
            ExecutedSQL,
            ErrorMessage,
            ExecutedBy,
            HostName,
            DurationMS,
            ParameterValues
            )
        VALUES (
            'Reporting.GetSalesReport',
            @SQL,
            ERROR_MESSAGE(),
            SUSER_SNAME(),
            HOST_NAME(),
            DATEDIFF(MILLISECOND, @ExecutionStartTime, @ExecutionEndTime),
            N'@TerritoryName = ' + ISNULL(@TerritoryName, 'NULL') + CHAR(10) +
            N'@SalesPersonName = ' + ISNULL(@SalesPersonName, 'NULL') + CHAR(10) +
            N'@ProductCategoryName = ' + ISNULL(@ProductCategoryName, 'NULL') + CHAR(10) +
            N'@StartDate = ' + ISNULL(CONVERT(NVARCHAR(30), @StartDate, 23), 'NULL') + CHAR(10) +
            N'@EndDate = ' + ISNULL(CONVERT(NVARCHAR(30), @EndDate, 23), 'NULL')
            );

        exec Reporting.spAudit
            @ProcedureName = 'Reporting.spRejectedInputTest',
            @Status = 'failed',
            @StartTime = @ExecutionStartTime,
            @EndTime = @ExecutionEndTime
    END CATCH;
end;
go

exec Reporting.spGetSalesReport @TerritoryName = 'Northwest';
exec Reporting.spGetSalesReport @SalesPersonName = 'David Campbell';
exec Reporting.spGetSalesReport @StartDate = '2014-01-01', @EndDate = '2014-12-31';
exec Reporting.spGetSalesReport @ProductCategoryName = ' Bikes ';
exec Reporting.spGetSalesReport;
select * from Reporting.ExecutionLog;
go

