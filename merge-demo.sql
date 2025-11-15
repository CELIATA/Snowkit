CREATE OR REPLACE PROCEDURE SBX_ATA.PUBLIC.SP_UTL_MERGE_TYPE("SRC_SCHEMA" VARCHAR(16777216), "SRC_TABLE" VARCHAR(16777216), "TGT_SCHEMA" VARCHAR(16777216), "TGT_TABLE" VARCHAR(16777216), "PRIMARY_KEY" VARCHAR(16777216), "PROCESS_RUN_ID" VARCHAR(16777216))
RETURNS VARCHAR(16777216)
LANGUAGE SQL
EXECUTE AS OWNER
AS '
DECLARE
    l_merge_key_col_list ARRAY;  -- Birincil anahtar sütunların listesi
    l_full_column_list_s ARRAY;    -- Tüm sütunların listesi
    l_full_column_list_t ARRAY;    -- Tüm sütunların listesi
    l_update_col_list ARRAY;     -- Güncellenecek sütunların listesi
    select_statement VARCHAR;
    l_insert_col_stmt_list_source ARRAY; -- Kaynak tablo için ekleme sütunları
    l_insert_col_stmt_list_target ARRAY;
    l_join_col_list ARRAY;       -- Join için kullanılan sütunların listesi
    l_hash_list_s ARRAY;
    l_hash_list_t ARRAY;
    output STRING;
    res RESULTSET;
BEGIN
    l_merge_key_col_list  :=  ARRAY_CONSTRUCT();
    l_full_column_list_s :=  ARRAY_CONSTRUCT();;
    l_full_column_list_t :=  ARRAY_CONSTRUCT();; 
    l_update_col_list :=  ARRAY_CONSTRUCT();;   
    l_insert_col_stmt_list_target :=  ARRAY_CONSTRUCT();; 
    l_insert_col_stmt_list_source :=  ARRAY_CONSTRUCT();; 
    l_join_col_list :=  ARRAY_CONSTRUCT();;
   
    
 res  := (SELECT COLUMN_NAME 
         FROM INFORMATION_SCHEMA.COLUMNS
         WHERE UPPER(TABLE_SCHEMA) = UPPER(:SRC_SCHEMA)
         AND UPPER(TABLE_NAME) =   UPPER(:SRC_TABLE));
LET  cur CURSOR FOR res;
          FOR row_variable IN cur DO
         
    --     Dinamik listeleri oluştur
         l_full_column_list_s := ARRAY_APPEND(l_full_column_list_s,'' S.'' || row_variable.COLUMN_NAME);
         l_full_column_list_t := ARRAY_APPEND(l_full_column_list_t,'' T.'' || row_variable.COLUMN_NAME);
          
          IF (PRIMARY_KEY = row_variable.COLUMN_NAME) THEN
           l_join_col_list := ARRAY_APPEND(l_join_col_list, ''T.'' || row_variable.COLUMN_NAME || '' = S.'' || row_variable.COLUMN_NAME);
        ELSE
           l_update_col_list := ARRAY_APPEND(l_update_col_list, ''T.'' || row_variable.COLUMN_NAME || '' = S.'' || row_variable.COLUMN_NAME);
        END IF;
        l_insert_col_stmt_list_target := ARRAY_APPEND(l_insert_col_stmt_list_target, row_variable.COLUMN_NAME);
         l_insert_col_stmt_list_source := ARRAY_APPEND(l_insert_col_stmt_list_source,''S.'' ||  row_variable.COLUMN_NAME);
            END FOR;

  l_hash_list_s := ARRAY_CONSTRUCT(ARRAY_TO_STRING(l_full_column_list_s, '', ''));
  l_hash_list_t := ARRAY_CONSTRUCT(ARRAY_TO_STRING(l_full_column_list_t, '', ''));
  
 
  select_statement := ''MERGE INTO '' || TGT_SCHEMA || ''.'' || TGT_TABLE || '' T 
         USING (
             SELECT '' || ARRAY_TO_STRING(l_full_column_list_s, '', '') || '', 
                 --  '''''' || PUBLIC.HASH_DIFF(l_hash_list_s) ||''''''  AS HASH_VALUE, 
                    CASE WHEN TRY_TO_NUMBER(TO_VARCHAR('''''' || PROCESS_RUN_ID || '''''')) IS NULL 
                         THEN MD5_NUMBER_LOWER64('''''' || PROCESS_RUN_ID || '''''') 
                         ELSE '''''' || PROCESS_RUN_ID || '''''' END AS PROCESS_RUN_ID 
             FROM '' || SRC_SCHEMA || ''.'' || SRC_TABLE || '' S
         ) S 
         ON '' || ARRAY_TO_STRING(l_join_col_list, '' AND '') || ''
         WHEN MATCHED AND  '''''' ||PUBLIC.HASH_DIFF(l_hash_list_s)||''''''  <> '''''' ||PUBLIC.HASH_DIFF(l_hash_list_t)||''''''  THEN 
             UPDATE SET '' || ARRAY_TO_STRING(l_update_col_list, '', '') || ''

         WHEN NOT MATCHED THEN 
             INSERT ('' || ARRAY_TO_STRING(l_insert_col_stmt_list_target, '', '') || '')
             VALUES ('' || ARRAY_TO_STRING(l_insert_col_stmt_list_source, '', '') || '')'';
  

   res := (EXECUTE IMMEDIATE :select_statement);
        
       RETURN l_hash_list_s;
END;
';