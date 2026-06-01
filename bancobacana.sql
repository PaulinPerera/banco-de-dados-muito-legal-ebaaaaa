CREATE TABLE Feriados_Fixos (
    Dia_Mes VARCHAR(5) PRIMARY KEY,
    Descricao NVARCHAR(50)
);

CREATE TABLE Feriados_Do_Ano (
    Data_Feriado DATE PRIMARY KEY,
    Descricao NVARCHAR(50)
);

CREATE TABLE Produto (
    ID_Produto INT IDENTITY(1,1) PRIMARY KEY,
    Descricao NVARCHAR(40),
    Unidade VARCHAR(2)
);

CREATE TABLE Saldo (
    ID_Produto INT PRIMARY KEY FOREIGN KEY REFERENCES Produto(ID_Produto),
    Saldo_Produto DECIMAL(10,2) NOT NULL DEFAULT 0
);

CREATE TABLE Venda (
    ID_Venda INT PRIMARY KEY,
    Data_Venda DATE,
    ID_Cliente INT,
    ID_Produto INT FOREIGN KEY REFERENCES Produto(ID_Produto),
    QTD_Venda INT,
    Valor_Total MONEY,
    Numero_Parcelas INT
);

CREATE TABLE Compra (
    ID_Compra INT PRIMARY KEY,
    Data_Compra DATE,
    ID_Cliente INT,
    ID_Produto INT FOREIGN KEY REFERENCES Produto(ID_Produto),
    QTD_Compra INT,
    Valor_Total MONEY,
    Numero_Parcelas INT
);

CREATE TABLE Contas_A_Receber (
    ID_Contas_A_Receber INT IDENTITY(1,1) PRIMARY KEY,
    ID_Venda INT FOREIGN KEY REFERENCES Venda(ID_Venda),
    Num_Parcela INT,
    Data_Vencimento DATE,
    Valor_Parcela MONEY,
    Data_Pagamento DATE NULL
);
GO

CREATE OR ALTER FUNCTION dbo.F_Proximo_Dia_Util (@Data AS DATE)
RETURNS DATE
AS
BEGIN
    DECLARE @Data_Aux DATE = @Data;
    DECLARE @Eh_Util BIT = 0;

    WHILE @Eh_Util = 0
    BEGIN

        IF DATEPART(WEEKDAY, @Data_Aux) IN (1, 7)
        BEGIN
            SET @Data_Aux = DATEADD(DAY, 1, @Data_Aux);
            CONTINUE;
        END

        IF EXISTS (
            SELECT 1 FROM Feriados_Fixos 
            WHERE Dia_Mes = RIGHT('0' + CAST(DAY(@Data_Aux) AS VARCHAR(2)), 2) + '/' + RIGHT('0' + CAST(MONTH(@Data_Aux) AS VARCHAR(2)), 2)
        )
        BEGIN
            SET @Data_Aux = DATEADD(DAY, 1, @Data_Aux);
            CONTINUE;
        END

        IF EXISTS (
            SELECT 1 FROM Feriados_Do_Ano 
            WHERE Data_Feriado = @Data_Aux
        )
        BEGIN
            SET @Data_Aux = DATEADD(DAY, 1, @Data_Aux);
            CONTINUE;
        END

        SET @Eh_Util = 1;
    END

    RETURN @Data_Aux;
END;
GO

CREATE OR ALTER TRIGGER TRG_Compra_Estoque
ON Compra
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE S
    SET S.Saldo_Produto = S.Saldo_Produto + I.QTD_Compra
    FROM Saldo S
    INNER JOIN inserted I ON S.ID_Produto = I.ID_Produto;
END;
GO

CREATE OR ALTER TRIGGER TRG_Venda_Apos_Inserir
ON Venda
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE S
    SET S.Saldo_Produto = S.Saldo_Produto - I.QTD_Venda
    FROM Saldo S
    INNER JOIN inserted I ON S.ID_Produto = I.ID_Produto;

    WITH CTE_Parcelas AS (

        SELECT 
            ID_Venda,
            Numero_Parcelas,
            1 AS Num_Parcela,
            DATEADD(MONTH, 1, Data_Venda) AS Data_Sugerida,
            Valor_Total / Numero_Parcelas AS Valor_Parcela
        FROM inserted
        WHERE Numero_Parcelas > 0

        UNION ALL

        SELECT 
            ID_Venda,
            Numero_Parcelas,
            Num_Parcela + 1,
            DATEADD(MONTH, 1, Data_Sugerida),
            Valor_Parcela
        FROM CTE_Parcelas
        WHERE Num_Parcela < Numero_Parcelas
    )
    INSERT INTO Contas_A_Receber (ID_Venda, Num_Parcela, Data_Vencimento, Valor_Parcela, Data_Pagamento)
    SELECT 
        ID_Venda,
        Num_Parcela,
        dbo.F_Proximo_Dia_Util(Data_Sugerida),
        Valor_Parcela,
        NULL
    FROM CTE_Parcelas
    OPTION (MAXRECURSION 0);
END;
GO

INSERT INTO Feriados_Fixos (Dia_Mes, Descricao) VALUES ('15/11', 'Proclamação da República');
INSERT INTO Feriados_Do_Ano (Data_Feriado, Descricao) VALUES ('2026-04-03', 'Sexta-feira Santa');

INSERT INTO Produto (Descricao, Unidade) VALUES ('Notebook Gamer', 'UN');
INSERT INTO Saldo (ID_Produto, Saldo_Produto) VALUES (1, 10.00);

INSERT INTO Compra (ID_Compra, Data_Compra, ID_Cliente, ID_Produto, QTD_Compra, Valor_Total, Numero_Parcelas)
VALUES (101, '2026-03-01', 50, 1, 5, 25000.00, 1);

INSERT INTO Venda (ID_Venda, Data_Venda, ID_Cliente, ID_Produto, QTD_Venda, Valor_Total, Numero_Parcelas)
VALUES (501, '2026-09-15', 99, 1, 3, 18000.00, 9);

INSERT INTO Compra (ID_Compra, Data_Compra, ID_Cliente, ID_Produto, QTD_Compra, Valor_Total, Numero_Parcelas)
VALUES (46, '2001-09-11', 3, 1, 23, 9384.00, 54);

SELECT P.Descricao, S.Saldo_Produto FROM Saldo S
INNER JOIN Produto P ON S.ID_Produto = P.ID_Produto;

SELECT ID_Venda, Num_Parcela, Data_Vencimento, Valor_Parcela FROM Contas_A_Receber;