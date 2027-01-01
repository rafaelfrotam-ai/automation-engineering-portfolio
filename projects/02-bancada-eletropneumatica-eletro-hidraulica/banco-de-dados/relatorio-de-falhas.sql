-- Relatório de falhas do Projeto 2: quais mais se repetem e quanto tempo ficam ativas.
-- Um alarme ainda ativo entra na contagem, mas não no tempo.
SELECT
  CASE AlarmId
    WHEN 1 THEN 'Emergência'
    WHEN 2 THEN 'Relé de segurança não desarmou'
    WHEN 3 THEN 'Sensores do A'
    WHEN 4 THEN 'Sensores do B'
    WHEN 5 THEN 'Movimento acima do prazo'
    WHEN 6 THEN 'Posição incompatível'
  END AS "Falha",
  COUNT(*) AS "Vezes",
  ROUND(AVG((TSInactive - TSActive) / 10000000.0), 1) AS "Tempo médio ativa (s)",
  datetime(MAX(TSActive + OffsetActive * 600000000) / 10000000 - 11644473600, 'unixepoch') AS "Última vez"
FROM TblAlarm
GROUP BY AlarmId
ORDER BY COUNT(*) DESC, MAX(TSActive) DESC;
