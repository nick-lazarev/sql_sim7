use AdventureWorks2022
go

if object_id('Reporting.RejectedInput', 'U') is not null
    drop table Reporting.RejectedInput;
go

create table Reporting.RejectedInput (
    LogID int identity(1,1) primary key,
    ProcedureName nvarchar(100),
    Parameter nvarchar(100),
    Value nvarchar(100),
    ExecutionDate datetime default getdate(),
    ErrorMessage nvarchar(100),
    ExecutedBy nvarchar(100),
    HostName nvarchar(100)
);
go

if object_id('Reporting.spValidateInput', 'P') is not null
    drop procedure Reporting.spValidateInput;
go

create procedure Reporting.spValidateInput
    @ProcedureName NVARCHAR(100),
    @ParamName NVARCHAR(100),
    @ParamValue NVARCHAR(MAX)
as
begin
    set @ParamValue = lower(@ParamValue);
    
    declare @ExecutionStartTime DATETIME2 = SYSDATETIME();

    if @ParamValue IS NOT NULL AND
       (@ParamValue LIKE '%;--%' OR
        @ParamValue LIKE '%drop%' OR
        @ParamValue LIKE '%insert%' OR
        @ParamValue LIKE '%exec%')
    begin
        insert into Reporting.RejectedInput (
            ProcedureName,
            Parameter,
            Value,
            ErrorMessage,
            ExecutedBy,
            HostName
        )
        values (
            @ProcedureName,
            @ParamName,
            @ParamValue,
            'Rejected input',
            SUSER_SNAME(),
            HOST_NAME()
        );

        declare @ExecutionEndTime DATETIME2 = SYSDATETIME();
        exec Reporting.spAudit
            @ProcedureName = 'Reporting.spRejectedInputTest',
            @Status = 'secure',
            @StartTime = @ExecutionStartTime,
            @EndTime = @ExecutionEndTime

        ;throw 50001, 'Rejected input', 1;
    end
end;
go

if object_id('Reporting.spRejectedInputTest', 'P') is not null
    drop procedure Reporting.spRejectedInputTest;
go

create procedure Reporting.spRejectedInputTest
    @Msg nvarchar(50) = null
as
begin

    set nocount on;

    DECLARE @ExecutionStartTime DATETIME2 = SYSDATETIME();
    DECLARE @ExecutionEndTime DATETIME2 = null;
    
    exec Reporting.spValidateInput
    @ProcedureName = 'Reporting.spRejectedInputTest',
    @ParamName = '@Msg',
    @ParamValue = @Msg

    exec sp_executesql
        N'print(@Msg)',
        @Msg = @Msg;

    set @ExecutionEndTime = SYSDATETIME();
    exec Reporting.spAudit
        @ProcedureName = 'Reporting.spRejectedInputTest',
        @Status = 'secure',
        @StartTime = @ExecutionStartTime,
        @EndTime = @ExecutionEndTime
end;
go

exec Reporting.spRejectedInputTest @Msg = 'Message exec';
select * from Reporting.RejectedInput;
go