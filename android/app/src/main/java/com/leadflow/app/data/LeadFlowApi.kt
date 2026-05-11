package com.leadflow.app.data

import com.leadflow.app.BuildConfig
import okhttp3.OkHttpClient
import okhttp3.logging.HttpLoggingInterceptor
import retrofit2.Response
import retrofit2.Retrofit
import retrofit2.converter.gson.GsonConverterFactory
import retrofit2.http.Body
import retrofit2.http.GET
import retrofit2.http.PATCH
import retrofit2.http.POST
import retrofit2.http.Path
import retrofit2.http.Query

interface LeadFlowApi {
    @POST("sessions")
    suspend fun login(@Body request: LoginRequest): Response<ApiEnvelope<SessionData>>

    @GET("leads/assigned")
    suspend fun assignedLeads(
        @Query("page") page: Int = 1,
        @Query("per_page") perPage: Int = 25,
    ): Response<PaginatedEnvelope<List<LeadSummary>>>

    @GET("leads/{id}")
    suspend fun leadDetail(@Path("id") id: String): Response<ApiEnvelope<LeadDetail>>

    @PATCH("leads/{id}/stage")
    suspend fun updateStage(
        @Path("id") id: String,
        @Body request: StageUpdateRequest,
    ): Response<ApiEnvelope<LeadDetail>>

    @POST("leads/{id}/notes")
    suspend fun addNote(
        @Path("id") id: String,
        @Body request: NoteRequest,
    ): Response<ApiEnvelope<Note>>
}

object ApiClient {
    fun create(tokenProvider: () -> String?): LeadFlowApi {
        val logger = HttpLoggingInterceptor().apply {
            level = HttpLoggingInterceptor.Level.BASIC
        }

        val client = OkHttpClient.Builder()
            .addInterceptor { chain ->
                val token = tokenProvider()
                val requestBuilder = chain.request().newBuilder()

                if (!token.isNullOrBlank()) {
                    requestBuilder.header("Authorization", "Bearer $token")
                }

                chain.proceed(requestBuilder.build())
            }
            .addInterceptor(logger)
            .build()

        return Retrofit.Builder()
            .baseUrl(BuildConfig.LEADFLOW_API_BASE_URL)
            .client(client)
            .addConverterFactory(GsonConverterFactory.create())
            .build()
            .create(LeadFlowApi::class.java)
    }
}

data class ApiEnvelope<T>(
    val data: T?,
    val errors: ApiError? = null,
)

data class PaginatedEnvelope<T>(
    val data: T?,
    val meta: PageMeta?,
    val errors: ApiError? = null,
)

data class ApiError(
    val message: String?,
    val code: String?,
)

data class PageMeta(
    val page: Int,
    val per_page: Int,
    val total: Int,
    val total_pages: Int,
)

data class LoginRequest(
    val email: String,
    val password: String,
)

data class SessionData(
    val token: String,
    val user: User,
)

data class User(
    val id: String,
    val organization_id: String,
    val name: String,
    val email: String,
    val role: String,
    val available: Boolean,
)

data class LeadSummary(
    val id: String,
    val name: String,
    val phone: String?,
    val email: String?,
    val company: String?,
    val city: String?,
    val priority: String,
    val stage: Stage,
    val assigned_user: NamedRef?,
    val assigned_team: NamedRef?,
    val last_activity_at: String?,
    val inserted_at: String?,
)

data class LeadDetail(
    val id: String,
    val name: String,
    val phone: String?,
    val email: String?,
    val company: String?,
    val city: String?,
    val priority: String,
    val stage: Stage,
    val assigned_user: NamedRef?,
    val assigned_team: NamedRef?,
    val pipeline: Pipeline,
    val source: NamedRef?,
    val campaign: NamedRef?,
    val notes: List<Note>,
    val last_activity_at: String?,
    val inserted_at: String?,
)

data class Pipeline(
    val id: String,
    val name: String,
    val stages: List<Stage>,
)

data class Stage(
    val id: String,
    val name: String,
    val category: String,
    val position: Int? = null,
)

data class NamedRef(
    val id: String,
    val name: String,
)

data class Note(
    val id: String,
    val body: String,
    val author_name: String? = null,
    val inserted_at: String? = null,
)

data class StageUpdateRequest(
    val stage_id: String,
)

data class NoteRequest(
    val body: String,
)
