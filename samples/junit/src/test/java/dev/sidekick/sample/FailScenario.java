package dev.sidekick.sample;
import org.junit.Test;
import static org.junit.Assert.fail;
public class FailScenario {
    @Test public void fails() { fail("Intentional Sidekick failure scenario"); }
}
