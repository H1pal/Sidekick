package dev.sidekick.connection

import dev.sidekick.intellij.ProjectIdentity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import java.util.UUID

class ProjectIdentityTest {
    @Test fun `abbreviated UUID does not alias another project and its replacement persists`() {
        val canonical = "00000001-0001-0001-0001-000000000001"
        val otherProject = identityWith(canonical)
        val project = identityWith("1-1-1-1-1")

        val replacement = project.id()

        assertNotEquals(otherProject.id(), replacement)
        assertEquals(replacement.toString(), project.getState().id)
        assertEquals(replacement, project.id())
        assertEquals(replacement, identityWith(project.getState().id).id())
    }

    @Test fun `canonical UUIDs retain their value and stored case`() {
        val lowercase = "abcdef00-0000-4000-8000-000000000001"
        val uppercase = "ABCDEF00-0000-4000-8000-000000000001"

        for (stored in listOf(lowercase, uppercase)) {
            val project = identityWith(stored)
            assertEquals(UUID.fromString(lowercase), project.id())
            assertEquals(stored, project.getState().id)
        }
    }

    private fun identityWith(stored: String) = ProjectIdentity().apply {
        loadState(ProjectIdentity.IdentityState().apply { id = stored })
    }
}
