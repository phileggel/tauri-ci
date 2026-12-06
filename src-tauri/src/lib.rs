//! The sample every shared workflow runs on: one window, one command, one table whose
//! query sqlx checks at compile time against a database built from the migrations.

use sqlx::SqlitePool;
use sqlx::sqlite::SqliteConnectOptions;
use tauri::Manager;

pub async fn count_notes(pool: &SqlitePool) -> Result<i64, sqlx::Error> {
    sqlx::query_scalar!(r#"SELECT COUNT(*) AS "count!: i64" FROM notes"#)
        .fetch_one(pool)
        .await
}

#[tauri::command]
async fn note_count(pool: tauri::State<'_, SqlitePool>) -> Result<i64, String> {
    count_notes(pool.inner()).await.map_err(|e| e.to_string())
}

pub fn run() {
    tauri::Builder::default()
        .setup(|app| {
            let dir = app.path().app_data_dir()?;
            std::fs::create_dir_all(&dir)?;
            // A path, not a URL built from it: a Windows path does not read as one.
            let options = SqliteConnectOptions::new()
                .filename(dir.join("sample.sqlite"))
                .create_if_missing(true);
            let pool = tauri::async_runtime::block_on(async {
                let pool = SqlitePool::connect_with(options).await?;
                sqlx::migrate!().run(&pool).await?;
                Ok::<_, Box<dyn std::error::Error>>(pool)
            })?;
            app.manage(pool);
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![note_count])
        .run(tauri::generate_context!())
        .expect("the sample app failed to start");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn a_new_database_has_no_notes() {
        let pool = SqlitePool::connect("sqlite::memory:").await.unwrap();
        sqlx::migrate!().run(&pool).await.unwrap();
        assert_eq!(count_notes(&pool).await.unwrap(), 0);
    }
}
