-- Histórico de alarmes do Projeto 2, do mais novo para o mais antigo.
-- O CLP grava a hora em UTC, em unidades de 100 ns desde 1601. Offset é o fuso, em minutos.
SELECT
  datetime(TSActive   / 10000000 - 11644473600 + OffsetActive   * 60, 'unixepoch') AS "Entrou",
  CASE AlarmId
    WHEN 1 THEN 'Emergência'
    WHEN 2 THEN 'Relé de segurança não desarmou'
    WHEN 3 THEN 'Sensores do A'
    WHEN 4 THEN 'Sensores do B'
    WHEN 5 THEN 'Movimento acima do prazo'
    WHEN 6 THEN 'Posição incompatível'
  END AS "Alarme",
  datetime(TSInactive / 10000000 - 11644473600 + OffsetInactive * 60, 'unixepoch') AS "Saiu"
FROM TblAlarm
ORDER BY TSActive DESC;
