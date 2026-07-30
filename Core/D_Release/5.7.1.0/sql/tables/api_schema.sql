IF NOT EXISTS ( SELECT  *
                FROM    sys.schemas
                WHERE   name = N'api' ) begin
    EXEC('CREATE SCHEMA [api] AUTHORIZATION [dbo]');
end