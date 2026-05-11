package com.leadflow.app.data

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.sessionDataStore by preferencesDataStore(name = "leadflow_session")

class SessionStore(private val context: Context) {
    private val tokenKey = stringPreferencesKey("api_token")

    val token: Flow<String?> = context.sessionDataStore.data.map { preferences ->
        preferences[tokenKey]
    }

    suspend fun saveToken(token: String) {
        context.sessionDataStore.edit { preferences ->
            preferences[tokenKey] = token
        }
    }

    suspend fun clearToken() {
        context.sessionDataStore.edit { preferences ->
            preferences.remove(tokenKey)
        }
    }
}
