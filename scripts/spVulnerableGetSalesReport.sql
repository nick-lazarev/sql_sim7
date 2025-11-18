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

if object_id('Reporting.spVulnerableGetSalesReport', 'P') is not null
    drop procedure Reporting.spVulnerableGetSalesReport;
go

create procedure Reporting.spVulnerableGetSalesReport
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
        WHERE 
            ST.Name = @TerritoryName
            AND (P.FirstName + '' '' + P.LastName) like ''%'' + @SalesPersonName + ''%''
            AND PC.Name like ''%'' + @ProductCategoryName + ''%''
            AND SOH.OrderDate >= @StartDate
            AND SOH.OrderDate <= @EndDate
        ';

        EXEC(@SQL);
        
        set @ExecutionEndTime = SYSDATETIME();
        exec Reporting.spAudit
            @ProcedureName = 'Reporting.spVulnerableGetSalesReport',
            @Status = 'secure',
            @StartTime = @ExecutionStartTime,
            @EndTime = @ExecutionEndTime

    END TRY
    BEGIN CATCH
        set @ExecutionEndTime = SYSDATETIME();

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
            DATEDIFF(MILLISECOND, @ExecutionStartTime, SYSDATETIME()),
            N'@TerritoryName = ' + ISNULL(@TerritoryName, 'NULL') + CHAR(10) +
            N'@SalesPersonName = ' + ISNULL(@SalesPersonName, 'NULL') + CHAR(10) +
            N'@ProductCategoryName = ' + ISNULL(@ProductCategoryName, 'NULL') + CHAR(10) +
            N'@StartDate = ' + ISNULL(CONVERT(NVARCHAR(30), @StartDate, 23), 'NULL') + CHAR(10) +
            N'@EndDate = ' + ISNULL(CONVERT(NVARCHAR(30), @EndDate, 23), 'NULL')
            );

        exec Reporting.spAudit
            @ProcedureName = 'Reporting.spVulnerableGetSalesReport',
            @Status = 'failed',
            @StartTime = @ExecutionStartTime,
            @EndTime = @ExecutionEndTime

    END CATCH;
end;
go

exec Reporting.spVulnerableGetSalesReport @TerritoryName = 'Northwest';
exec Reporting.spVulnerableGetSalesReport @SalesPersonName = 'David Campbell';
exec Reporting.spVulnerableGetSalesReport @StartDate = '2014-01-01', @EndDate = '2014-12-31';
exec Reporting.spVulnerableGetSalesReport @ProductCategoryName = ' Bikes ';
exec Reporting.spVulnerableGetSalesReport;
select * from Reporting.ExecutionLog;
go

