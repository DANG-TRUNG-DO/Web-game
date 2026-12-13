package com.arcadia.platform.architecture;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.lang.ArchRule;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import java.util.List;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

class ModuleBoundaryArchTest {

    private static final List<String> MODULES = List.of(
            "identity",
            "player",
            "catalog",
            "gamelaunch",
            "activity",
            "leaderboard"
    );

    private static JavaClasses importedClasses;

    @BeforeAll
    static void importClasses() {
        importedClasses = new ClassFileImporter()
                .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS)
                .importPackages("com.arcadia.platform");
    }

    @Test
    void domainLayerMustNotDependOnOuterLayers() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..modules..domain..")
                .should().dependOnClassesThat()
                .resideInAnyPackage(
                        "..modules..presentation..",
                        "..modules..infrastructure..",
                        "..modules..application.."
                );
        rule.check(importedClasses);
    }

    @Test
    void sharedPackageMustNotDependOnBusinessModules() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..shared..")
                .should().dependOnClassesThat()
                .resideInAPackage("..modules..");
        rule.check(importedClasses);
    }

    @Test
    void identityModuleMustBeIndependentOfOtherModules() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..modules.identity..")
                .should().dependOnClassesThat()
                .resideInAnyPackage(
                        "..modules.player..",
                        "..modules.catalog..",
                        "..modules.gamelaunch..",
                        "..modules.activity..",
                        "..modules.leaderboard.."
                );
        rule.check(importedClasses);
    }

    @Test
    void catalogModuleMustBeIndependentOfOtherModules() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..modules.catalog..")
                .should().dependOnClassesThat()
                .resideInAnyPackage(
                        "..modules.identity..",
                        "..modules.player..",
                        "..modules.gamelaunch..",
                        "..modules.activity..",
                        "..modules.leaderboard.."
                );
        rule.check(importedClasses);
    }

    @Test
    void noModuleMayAccessAnotherModulesDomainInfrastructureOrPresentation() {
        for (String sourceModule : MODULES) {
            for (String targetModule : MODULES) {
                if (sourceModule.equals(targetModule)) {
                    continue;
                }
                ArchRule rule = noClasses()
                        .that().resideInAPackage("..modules." + sourceModule + "..")
                        .should().dependOnClassesThat()
                        .resideInAnyPackage(
                                "..modules." + targetModule + ".domain..",
                                "..modules." + targetModule + ".infrastructure..",
                                "..modules." + targetModule + ".presentation.."
                        );
                rule.check(importedClasses);
            }
        }
    }
}
