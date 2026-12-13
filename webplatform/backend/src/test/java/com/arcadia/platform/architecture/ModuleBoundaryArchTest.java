package com.arcadia.platform.architecture;

import com.tngtech.archunit.core.domain.JavaClasses;
import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import com.tngtech.archunit.lang.ArchRule;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

class ModuleBoundaryArchTest {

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
                        "..modules.gamelaunch.."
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
                        "..modules.gamelaunch.."
                );
        rule.check(importedClasses);
    }

    @Test
    void playerModuleMustNotAccessIdentityDomainOrInfrastructure() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..modules.player..")
                .should().dependOnClassesThat()
                .resideInAnyPackage(
                        "..modules.identity.domain..",
                        "..modules.identity.infrastructure..",
                        "..modules.catalog..",
                        "..modules.gamelaunch.."
                );
        rule.check(importedClasses);
    }

    @Test
    void gameLaunchModuleMustOnlyUseApplicationInterfacesOfOtherModules() {
        ArchRule rule = noClasses()
                .that().resideInAPackage("..modules.gamelaunch..")
                .should().dependOnClassesThat()
                .resideInAnyPackage(
                        "..modules.catalog.domain..",
                        "..modules.catalog.infrastructure..",
                        "..modules.catalog.presentation..",
                        "..modules.identity.domain..",
                        "..modules.identity.infrastructure..",
                        "..modules.player.domain..",
                        "..modules.player.infrastructure..",
                        "..modules.player.presentation.."
                );
        rule.check(importedClasses);
    }
}
