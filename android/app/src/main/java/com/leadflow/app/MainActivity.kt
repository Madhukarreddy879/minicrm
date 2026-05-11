package com.leadflow.app

import android.app.Application
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.AssistChip
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewModelScope
import com.leadflow.app.data.ApiClient
import com.leadflow.app.data.LeadDetail
import com.leadflow.app.data.LeadFlowApi
import com.leadflow.app.data.LeadSummary
import com.leadflow.app.data.LoginRequest
import com.leadflow.app.data.NoteRequest
import com.leadflow.app.data.SessionStore
import com.leadflow.app.data.StageUpdateRequest
import com.leadflow.app.data.User
import com.leadflow.app.ui.theme.LeadFlowTheme
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import retrofit2.Response

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            LeadFlowTheme {
                Surface(modifier = Modifier.fillMaxSize()) {
                    LeadFlowApp()
                }
            }
        }
    }
}

enum class AppScreen {
    CheckingSession,
    Login,
    Leads,
    LeadDetail,
}

data class AppUiState(
    val screen: AppScreen = AppScreen.CheckingSession,
    val email: String = "",
    val password: String = "",
    val user: User? = null,
    val leads: List<LeadSummary> = emptyList(),
    val selectedLead: LeadDetail? = null,
    val noteBody: String = "",
    val loading: Boolean = false,
    val error: String? = null,
)

class LeadFlowViewModel(application: Application) : AndroidViewModel(application) {
    private val sessionStore = SessionStore(application)
    private var token: String? = null
    private val api: LeadFlowApi = ApiClient.create { token }
    private val _uiState = MutableStateFlow(AppUiState())

    val uiState = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            token = sessionStore.token.first()

            if (token.isNullOrBlank()) {
                _uiState.update { it.copy(screen = AppScreen.Login) }
            } else {
                loadAssignedLeads()
            }
        }
    }

    fun updateEmail(email: String) {
        _uiState.update { it.copy(email = email) }
    }

    fun updatePassword(password: String) {
        _uiState.update { it.copy(password = password) }
    }

    fun updateNoteBody(noteBody: String) {
        _uiState.update { it.copy(noteBody = noteBody) }
    }

    fun login() {
        val state = _uiState.value
        if (state.email.isBlank() || state.password.isBlank()) {
            _uiState.update { it.copy(error = "Enter email and password.") }
            return
        }

        viewModelScope.launch {
            runApiCall {
                val response = api.login(LoginRequest(state.email.trim(), state.password))
                val session = response.requireEnvelopeData()
                token = session.token
                sessionStore.saveToken(session.token)
                _uiState.update {
                    it.copy(
                        user = session.user,
                        password = "",
                        screen = AppScreen.Leads,
                    )
                }
                loadAssignedLeads()
            }
        }
    }

    fun logout() {
        viewModelScope.launch {
            token = null
            sessionStore.clearToken()
            _uiState.value = AppUiState(screen = AppScreen.Login)
        }
    }

    fun loadAssignedLeads() {
        viewModelScope.launch {
            runApiCall {
                val leads = api.assignedLeads().requirePageData()
                _uiState.update {
                    it.copy(
                        leads = leads,
                        selectedLead = null,
                        screen = AppScreen.Leads,
                    )
                }
            }
        }
    }

    fun openLead(leadId: String) {
        viewModelScope.launch {
            runApiCall {
                val lead = api.leadDetail(leadId).requireEnvelopeData()
                _uiState.update {
                    it.copy(selectedLead = lead, noteBody = "", screen = AppScreen.LeadDetail)
                }
            }
        }
    }

    fun goBackToLeads() {
        _uiState.update { it.copy(screen = AppScreen.Leads, selectedLead = null, noteBody = "") }
    }

    fun updateStage(stageId: String) {
        val lead = _uiState.value.selectedLead ?: return

        viewModelScope.launch {
            runApiCall {
                val updated = api.updateStage(lead.id, StageUpdateRequest(stageId)).requireEnvelopeData()
                _uiState.update { it.copy(selectedLead = updated) }
                refreshAssignedLeadsQuietly()
            }
        }
    }

    fun addNote() {
        val lead = _uiState.value.selectedLead ?: return
        val note = _uiState.value.noteBody.trim()

        if (note.isBlank()) {
            _uiState.update { it.copy(error = "Add a note before saving.") }
            return
        }

        viewModelScope.launch {
            runApiCall {
                api.addNote(lead.id, NoteRequest(note)).requireEnvelopeData()
                val updated = api.leadDetail(lead.id).requireEnvelopeData()
                _uiState.update { it.copy(selectedLead = updated, noteBody = "") }
            }
        }
    }

    private suspend fun refreshAssignedLeadsQuietly() {
        val leads = api.assignedLeads().requirePageData()
        _uiState.update { it.copy(leads = leads) }
    }

    private suspend fun runApiCall(block: suspend () -> Unit) {
        _uiState.update { it.copy(loading = true, error = null) }

        try {
            block()
        } catch (error: Throwable) {
            _uiState.update {
                it.copy(error = error.message ?: "Something went wrong.")
            }
        } finally {
            _uiState.update { it.copy(loading = false) }
        }
    }

    private fun <T> Response<com.leadflow.app.data.ApiEnvelope<T>>.requireEnvelopeData(): T {
        if (!isSuccessful) error("Request failed: HTTP ${code()}")
        return body()?.data ?: error("Empty response from LeadFlow.")
    }

    private fun <T> Response<com.leadflow.app.data.PaginatedEnvelope<T>>.requirePageData(): T {
        if (!isSuccessful) error("Request failed: HTTP ${code()}")
        return body()?.data ?: error("Empty response from LeadFlow.")
    }
}

@Composable
fun LeadFlowApp(viewModel: LeadFlowViewModel = viewModel()) {
    val state by viewModel.uiState.collectAsState()

    when (state.screen) {
        AppScreen.CheckingSession -> LoadingScreen()
        AppScreen.Login -> LoginScreen(state, viewModel)
        AppScreen.Leads -> LeadsScreen(state, viewModel)
        AppScreen.LeadDetail -> LeadDetailScreen(state, viewModel)
    }
}

@Composable
fun LoadingScreen() {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background),
        contentAlignment = Alignment.Center,
    ) {
        CircularProgressIndicator()
    }
}

@Composable
fun LoginScreen(state: AppUiState, viewModel: LeadFlowViewModel) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFFF5F6F3))
            .padding(24.dp),
        contentAlignment = Alignment.Center,
    ) {
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = Color.White),
            shape = RoundedCornerShape(18.dp),
        ) {
            Column(
                modifier = Modifier.padding(22.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Text(
                    text = "LeadFlow",
                    style = MaterialTheme.typography.headlineMedium,
                    fontWeight = FontWeight.Black,
                    color = Color(0xFF0F172A),
                )
                Text(
                    text = "Sign in to manage assigned calls.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = Color(0xFF64748B),
                )
                OutlinedTextField(
                    value = state.email,
                    onValueChange = viewModel::updateEmail,
                    modifier = Modifier.fillMaxWidth(),
                    label = { Text("Email") },
                    keyboardOptions = KeyboardOptions(
                        keyboardType = KeyboardType.Email,
                        imeAction = ImeAction.Next,
                    ),
                    singleLine = true,
                )
                OutlinedTextField(
                    value = state.password,
                    onValueChange = viewModel::updatePassword,
                    modifier = Modifier.fillMaxWidth(),
                    label = { Text("Password") },
                    visualTransformation = PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(
                        keyboardType = KeyboardType.Password,
                        imeAction = ImeAction.Done,
                    ),
                    singleLine = true,
                )
                ErrorText(state.error)
                Button(
                    onClick = viewModel::login,
                    enabled = !state.loading,
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(52.dp),
                    shape = RoundedCornerShape(14.dp),
                ) {
                    if (state.loading) {
                        CircularProgressIndicator(
                            modifier = Modifier
                                .height(20.dp)
                                .width(20.dp),
                            strokeWidth = 2.dp,
                        )
                    } else {
                        Text("Sign in")
                    }
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LeadsScreen(state: AppUiState, viewModel: LeadFlowViewModel) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Column {
                        Text("Assigned leads", fontWeight = FontWeight.Bold)
                        Text(
                            text = state.user?.name ?: "Caller workspace",
                            style = MaterialTheme.typography.bodySmall,
                            color = Color(0xFF64748B),
                        )
                    }
                },
                actions = {
                    TextButton(onClick = viewModel::loadAssignedLeads) {
                        Text("Refresh")
                    }
                    TextButton(onClick = viewModel::logout) {
                        Text("Logout")
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.White),
            )
        },
        containerColor = Color(0xFFF5F6F3),
    ) { padding ->
        Column(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            ErrorText(state.error)

            if (state.loading && state.leads.isEmpty()) {
                LoadingScreen()
            } else if (state.leads.isEmpty()) {
                EmptyState(
                    title = "No assigned leads",
                    body = "New assignments will appear here as soon as managers route leads to you.",
                )
            } else {
                LazyColumn(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    items(state.leads, key = { it.id }) { lead ->
                        LeadCard(lead = lead, onClick = { viewModel.openLead(lead.id) })
                    }
                }
            }
        }
    }
}

@Composable
fun LeadCard(lead: LeadSummary, onClick: () -> Unit) {
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick),
        colors = CardDefaults.cardColors(containerColor = Color.White),
        shape = RoundedCornerShape(16.dp),
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.Top,
            ) {
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = lead.name,
                        style = MaterialTheme.typography.titleMedium,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = listOfNotNull(lead.phone, lead.city, lead.company).joinToString(" · "),
                        style = MaterialTheme.typography.bodySmall,
                        color = Color(0xFF64748B),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                PriorityBadge(lead.priority)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                AssistChip(onClick = onClick, label = { Text(lead.stage.name) })
                lead.assigned_team?.let {
                    AssistChip(onClick = onClick, label = { Text(it.name) })
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LeadDetailScreen(state: AppUiState, viewModel: LeadFlowViewModel) {
    val lead = state.selectedLead
    val context = LocalContext.current

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(lead?.name ?: "Lead detail", fontWeight = FontWeight.Bold) },
                navigationIcon = {
                    TextButton(onClick = viewModel::goBackToLeads) {
                        Text("Back")
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.White),
            )
        },
        containerColor = Color(0xFFF5F6F3),
    ) { padding ->
        if (lead == null) {
            LoadingScreen()
            return@Scaffold
        }

        LazyColumn(
            modifier = Modifier
                .padding(padding)
                .fillMaxSize()
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item {
                Card(colors = CardDefaults.cardColors(containerColor = Color.White)) {
                    Column(
                        modifier = Modifier.padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Text(lead.name, style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Black)
                        Text(
                            text = listOfNotNull(lead.phone, lead.email, lead.city, lead.company)
                                .joinToString("\n"),
                            color = Color(0xFF475569),
                        )
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            PriorityBadge(lead.priority)
                            AssistChip(onClick = {}, label = { Text(lead.stage.name) })
                        }
                        Button(
                            onClick = {
                                lead.phone?.let { phone ->
                                    context.startActivity(Intent(Intent.ACTION_DIAL, Uri.parse("tel:$phone")))
                                }
                            },
                            enabled = !lead.phone.isNullOrBlank(),
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(14.dp),
                        ) {
                            Text("Call lead")
                        }
                    }
                }
            }

            item {
                DetailSection(title = "Stage") {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        lead.pipeline.stages.forEach { stage ->
                            FilterChip(
                                selected = stage.id == lead.stage.id,
                                onClick = { viewModel.updateStage(stage.id) },
                                label = { Text(stage.name) },
                            )
                        }
                    }
                }
            }

            item {
                DetailSection(title = "Add note") {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        OutlinedTextField(
                            value = state.noteBody,
                            onValueChange = viewModel::updateNoteBody,
                            modifier = Modifier.fillMaxWidth(),
                            label = { Text("Note") },
                            minLines = 3,
                        )
                        Button(
                            onClick = viewModel::addNote,
                            enabled = !state.loading,
                            modifier = Modifier.fillMaxWidth(),
                            shape = RoundedCornerShape(14.dp),
                        ) {
                            Text("Save note")
                        }
                    }
                }
            }

            item {
                DetailSection(title = "Notes") {
                    if (lead.notes.isEmpty()) {
                        Text("No notes yet.", color = Color(0xFF64748B))
                    } else {
                        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            lead.notes.forEach { note ->
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .background(Color(0xFFF8FAFC), RoundedCornerShape(12.dp))
                                        .padding(12.dp),
                                ) {
                                    Text(note.body)
                                    Text(
                                        text = note.author_name ?: "LeadFlow",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = Color(0xFF64748B),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            item {
                ErrorText(state.error)
            }
        }
    }
}

@Composable
fun DetailSection(title: String, content: @Composable () -> Unit) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = Color.White),
        shape = RoundedCornerShape(16.dp),
    ) {
        Column(
            modifier = Modifier.padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            content()
        }
    }
}

@Composable
fun EmptyState(title: String, body: String) {
    Card(
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = Color.White),
        shape = RoundedCornerShape(16.dp),
    ) {
        Column(
            modifier = Modifier.padding(22.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(title, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            Text(body, color = Color(0xFF64748B))
        }
    }
}

@Composable
fun PriorityBadge(priority: String) {
    val color = when (priority) {
        "urgent" -> Color(0xFFDC2626)
        "high" -> Color(0xFFD97706)
        "low" -> Color(0xFF64748B)
        else -> Color(0xFF059669)
    }

    Text(
        text = priority.uppercase(),
        color = color,
        style = MaterialTheme.typography.labelSmall,
        fontWeight = FontWeight.Black,
        modifier = Modifier
            .background(color.copy(alpha = 0.10f), RoundedCornerShape(999.dp))
            .padding(horizontal = 10.dp, vertical = 6.dp),
    )
}

@Composable
fun ErrorText(error: String?) {
    if (!error.isNullOrBlank()) {
        Text(
            text = error,
            color = Color(0xFFDC2626),
            style = MaterialTheme.typography.bodySmall,
            fontWeight = FontWeight.SemiBold,
        )
    }
}
