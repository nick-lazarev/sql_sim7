use AdventureWorks2022
go

if object_id('Reporting.Audit', 'U') is not null
    drop table Reporting.Audit;
go

create table Reporting.Audit (
    AuditID int identity(1,1) primary key,
    ProcedureName nvarchar(100),
    Status  nvarchar(50),
    Duration bigint,

    constraint CK_Reporting_Audit_Status check (Status in ('secure', 'failed', 'rejected input'))
);
go

if object_id('Reporting.spAudit', 'P') is not null
    drop procedure Reporting.spAudit;
go

create procedure Reporting.spAudit
    @ProcedureName nvarchar(100) = null,
    @Status  nvarchar(50) = null,
    @StartTime date = null,
    @EndTime date = null
as
begin
    set nocount on;

    DECLARE @ExecutionStartTime DATETIME2 = SYSDATETIME();
    set @ProcedureName = trim(@ProcedureName)
    set @Status = trim(@Status)

    if ((@ProcedureName is null or @ProcedureName = '')
        or (@Status is null or @Status not in ('secure', 'failed', 'rejected input'))
        or @StartTime is null
        or @EndTime is null
        or @EndTime < @StartTime
    )
    begin 
        DECLARE @ExecutionEndTime DATETIME2 = SYSDATETIME();

        insert into Reporting.Audit (
            ProcedureName,
            Status,
            Duration
        ) values (
            'Reporting.spAudit',
            'failed',
            DATEDIFF(MILLISECOND, @ExecutionEndTime, @ExecutionStartTime)
        )
        return;
    end
    
    insert into Reporting.Audit (
        ProcedureName,
        Status,
        Duration
    ) values (
        @ProcedureName,
        @Status,
        DATEDIFF(MILLISECOND, @EndTime, @StartTime)
    )
end
go

select
    ProcedureName,
    sum(case when Status = 'secure' then 1 else 0 end) as SecureExecutionCount,
    sum(case when Status = 'failed' then 1 else 0 end) as FailedExecutionCount,
    sum(case when Status = 'rejected input' then 1 else 0 end) as RejectedInputCount,
    avg(Duration) as AvgDuration
from Reporting.Audit
group by ProcedureName;
go
