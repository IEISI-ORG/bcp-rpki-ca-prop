%%%
Title = "Operational Guidelines for RPKI Delegated Certification Authorities"
abbrev = "Guidelines for RPKI CA Operators"
ipr = "trust200902"
area = "Internet"
workgroup = "SIDR Operations"
submissiontype = "IETF"
keyword = ["RPKI","BGP","routing security","certificate authority","operations"]
date = 2026-12-16T00:00:00Z

[seriesInfo]
name = "Internet-Draft"
value = "draft-sweetser-bcp-rpki-ca-03"
stream = "IETF"
status = "bcp"

[[author]]
initials="T. C."
surname="Sweetser"
fullname="Terence Charles Sweetser"
abbrev = "IEISI"
organization="Internet Engineering & Infrastructure Strategic Initiative"
 [author.address]
 email = "tcs@ieisi.org"
 phone = "+61 447 069 725"
 uri = "https://about.me/terry.sweetser"
  [author.address.postal]
  city = "Wynnum, QLD"
  country = "Australia"

%%%

.# Abstract

This document provides operational guidelines for Resource Public Key Infrastructure (RPKI) delegated Certification Authorities (CAs) and registry operators managing such delegations. It addresses common operational issues including CA availability problems, publication quality issues, and lifecycle management. The guidelines aim to improve the overall health and efficiency of the RPKI ecosystem by establishing best practices for CA operations and delegation management.

{mainmatter}

# Introduction

The Resource Public Key Infrastructure (RPKI) [@RFC6480] provides a framework for securing Internet routing through cryptographic attestation of IP address and AS number allocations. Regional Internet Registries (RIRs) and National Internet Registries (NIRs) may delegate RPKI certification authority (CA) operations to resource holders, allowing them to manage their own certificate issuance and publication.

While RPKI delegation provides operational flexibility and autonomy for resource holders, it also introduces potential failure modes that can negatively impact the broader RPKI ecosystem. Poorly operated delegated CAs can cause significant resource waste for RPKI validators, degrade overall system performance, and undermine confidence in RPKI deployment.

This document establishes operational guidelines for both delegated CA operators and registry operators managing such delegations. The guidelines address common operational issues including CA availability problems, publication inconsistencies, and lifecycle management challenges.

This document is complementary to [@I-D.ietf-sidrops-publication-server-bcp], which addresses the operation of RFC 8181 publication engines and their RRDP and rsync repositories. This document instead addresses the lifecycle management of delegated CAs and the oversight responsibilities of registry operators; where the two overlap on publication-engine mechanics, this document defers to that one.

The recommendations in this document are based on operational experience from RPKI deployments worldwide and analysis of problematic CA behaviors observed in production systems.

Readers unfamiliar with RPKI repository mechanics may wish to consult [@RFC6481] and [@RFC6489] for repository content structure, directory naming, and key rollover requirements, and [@RFC8182] for the RPKI Repository Delta Protocol (RRDP), an efficient alternative to rsync [@RFC5781] supporting caching and CDN deployment. [@CURE-NDSS24] provides statistical and security analysis of RPKI validator performance, with accompanying code at [@RP-CURE].

# Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in BCP 14 [@!RFC2119] [@!RFC8174] when, and only when, they appear in all capitals, as shown here.

This document uses the following terms:

Delegated CA: A certification authority that has been delegated RPKI certificate issuance authority by a registry operator,
and is operated by the resource holder rather than the registry [@RFC3647][@RFC5280].

Registry Operator: An organization (typically an RIR or NIR) that delegates RPKI CA authority to resource holders and maintains oversight of such delegations [@RFC7020][@RFC6484].

Publication Point: A repository location where RPKI objects (certificates, manifests, CRLs, ROAs, etc.) are published
and made available to relying parties [@RFC8181][@!I-D.ietf-sidrops-publication-server-bcp].

Flapping CA: A delegated CA that exhibits rapid or frequent changes in operational state, causing instability for relying party validators, analogous to route flapping in BGP.

Dead CA: A delegated CA that is persistently non-functional or unreachable for extended periods [@DEAD-CA].

Manifest: An RPKI signed object that lists the contents of a publication repository and provides integrity protection [@RFC9286], with manifest number handling further specified in [@RFC9981].

Relying Party (RP): An entity that uses RPKI data to make routing decisions, typically through RPKI validator software [@RFC6480].

# Problem Statement

Current RPKI delegation practices allow for several problematic operational scenarios that negatively impact the RPKI ecosystem.  Analysis of production RPKI systems has identified recurring patterns of CA misbehavior that waste validator resources and degrade system performance.

## CA Availability Issues

Delegated CAs may experience various availability problems:

Dead CAs: Some delegated CAs become completely offline for extended periods (weeks to months) yet remain referenced in the RPKI hierarchy, causing validators to accumulate hundreds of thousands of failed synchronization attempts over time [@DEAD-CA]. (#dead-ca-management) defines detection criteria and remediation.

Flapping CAs: Certain delegated CAs exhibit intermittent availability that causes cache thrashing in RPKI validators and creates uncertainty about the current state of published objects. (#flapping-ca-detection-and-mitigation) defines detection patterns and mitigations.

Slow CAs: Some delegated CAs respond to requests but with excessive latency, causing validator timeouts and retry storms. These CAs may appear functional but create significant operational burden.

Partial Failures: Delegated CAs may have some publication endpoints functioning while others fail, leading to inconsistent data availability and validator confusion.

## Publication Quality Issues

Beyond availability, delegated CAs may exhibit poor publication practices:

Stale Manifests: CAs that rarely update their manifests cause validators to repeatedly attempt synchronization of unchanged data, wasting network bandwidth and processing resources.

Inconsistent Publication: CAs may publish incomplete or inconsistent object sets, with manifests referencing objects that are not available or publishing objects not listed in manifests.

Clock Skew: CAs with incorrect system time may publish objects with validity periods that cause premature expiration or rejection by validators.

Malformed Objects: CAs may publish syntactically invalid or incorrectly signed objects, causing validator errors and potentially undermining security.

## Operational Anti-patterns

Several operational practices by delegated CAs create ecosystem-wide problems:

Resource Churn: Frequent unnecessary certificate reissuance creates processing overhead for validators and may indicate poor operational practices.

Publication Storms: Bulk updates that overwhelm validators or publication infrastructure, often due to poor change management.

Inconsistent Policies: Conflicting or rapidly changing ROA/ASPA publications that create uncertainty for relying parties.

# Operational Requirements for Delegated CAs

##  Availability and Reliability Standards

A delegated CA's objects are usable only while relying parties can fetch them. Sections 3.2 and 5.4 of [@I-D.ietf-sidrops-publication-server-bcp] call for both the CA-facing publication engine and the public-facing repository to be highly available; the targets below give CA operators concrete, registry-adjustable numbers to plan against.

### Availability Requirements

   - CA operators **SHOULD** maintain high availability (for example, greater than 99.5%) for all publication points over any 30-day period; specific availability targets and their enforcement are a registry-operator policy decision.
   - CA operators **SHOULD** implement redundant publication infrastructure with automatic failover capabilities; the appropriate degree of redundancy depends on operator scale and is a registry-operator policy decision rather than a global mandate.
   - CA operators **SHOULD** provide multiple publication endpoints with geographic diversity to minimize single points of failure, where operator scale and resources make this practical.
   - CA operators **MUST** monitor every publication point they operate, over both rsync and RRDP, and **MUST** raise an automated alert when any of them fails; (#ca-operator-self-monitoring) specifies the metrics and alert conditions.

### Infrastructure Requirements

   - CA operators **SHOULD** implement load balancing across publication points to distribute validator traffic, consistent with the multi-backend consistency requirements of [@I-D.ietf-sidrops-publication-server-bcp].
   - CA operators **SHOULD** use Content Distribution Networks (CDNs) or anycast addressing for global distribution of RPKI objects.
   - CA operators **SHOULD** maintain hot standby systems capable of taking over operations within one hour of primary system failure.
   - CA operators **SHOULD** implement DDoS protection and traffic shaping to handle validator traffic spikes.

## Publication Discipline

Delegated CA operators **MUST** follow disciplined publication practices to minimize validator burden:

### Manifest Management

   - CA operators **MUST** publish new manifests at regular intervals, **RECOMMENDED** to be between 4-8 hours for active CAs.
   - CA operators **MUST** ensure manifest validity periods provide sufficient operational windows, **RECOMMENDED** minimum of 24 hours.
   - CA operators **SHOULD NOT** allow manifest gaps (periods without valid manifests) longer than 24 hours except during planned maintenance; registry operators **MAY** set a stricter maximum as an operational policy.
   - CA operators **SHOULD** implement manifest publication schedules that are predictable and avoid unnecessary updates.

### Publication Practices

   - CA operators **MUST** submit each set of related changes (for example, new objects together with the manifest and CRL that list them) in a single multi-element query to the publication server [@RFC8181], as described in Section 3.4 of [@I-D.ietf-sidrops-publication-server-bcp], to prevent temporary inconsistencies between manifests and published objects. Making those changes visible to relying parties in a consistent order is the publication service's responsibility (Section 5.9.1 of [@I-D.ietf-sidrops-publication-server-bcp]).
   - CA operators **MUST** maintain consistent object naming and URI structure throughout the CA's operational lifetime.
   - CA operators **SHOULD NOT** publish manifest updates more frequently than every 30 minutes without operational justification. This governs how often a CA regenerates its manifest, distinct from the publication-engine resynchronization and RRDP delta-production limits in [@I-D.ietf-sidrops-publication-server-bcp].
   - CA operators **SHOULD** batch certificate operations to minimize publication frequency while maintaining security.

## Data Integrity and Consistency

Delegated CA operators **MUST** ensure the integrity and consistency of all published RPKI objects.

### Validation Requirements

   - CA operators **MUST** validate all RPKI objects before publication, including syntax, cryptographic signatures, and logical consistency. CRL Number extensions **SHOULD** be monotonically increasing and consistent with the corresponding manifest number, per [@RFC9829].
   - CA operators **MUST** implement automated testing of published repositories using standard RPKI validator software.
   - CA operators **MUST** maintain audit logs of all certificate operations; retention **SHOULD** be at least two years, subject to any longer period set by registry or jurisdictional requirements.
   - CA operators **MUST** synchronize time (NTP) across all infrastructure components; stratum 2 or better accuracy is **RECOMMENDED**.
   - CA operators using GPS-derived time sources **SHOULD** keep receiver hardware and firmware current to correctly handle the GPS week-number rollover, which recurs approximately every 19.6 years (a 1024-week cycle) and can cause outdated receivers to report an incorrect date.

### Operational Consistency

   - CA operators **SHOULD** implement configuration management systems to ensure consistent deployments across redundant infrastructure.
   - CA operators **SHOULD** maintain staging environments for testing changes before production deployment.
   - CA operators **SHOULD** implement automated backup and recovery procedures with regular testing of restore capabilities.
   - CA operators **SHOULD** coordinate planned maintenance activities with registry operators and the broader community when possible.

# Addressing Problematic CA Behaviors

## Flapping CA Detection and Mitigation

Flapping behavior represents one of the most disruptive operational problems for RPKI validators. CA operators and registry operators **MUST** implement measures to detect and prevent flapping behaviors.

### Flapping Patterns

Common flapping patterns include:

   - Rapid cycling between online and offline states with periods shorter than typical validator refresh intervals (< 1 hour)
   - Publication inconsistencies where repositories alternate between different content states
   - Intermittent network connectivity causing sporadic timeouts
   - Infrastructure instability causing frequent service interruptions

CA Operator Anti-Flapping Measures:

   - CA operators **MUST** implement circuit breaker patterns for failing dependencies to prevent cascading failures.
   - CA operators **MUST** use comprehensive health checks before bringing systems online after maintenance or failures.
   - CA operators **MUST** implement graceful degradation procedures rather than hard failures when possible.
   - CA operators **SHOULD** implement exponential backoff for automated recovery processes to prevent rapid cycling.

Registry Operator Flapping Detection:

   - Registry operators **SHOULD** implement automated flapping detection algorithms monitoring CA state changes over time.
   - Registry operators **SHOULD** apply progressive operational restrictions to a CA whose flapping persists after steps 1 to 3 of (#enforcement-escalation). Each restriction is subject to the registry's published policy and to the services the registry offers, and each is applied only if the previous one has not stopped the flapping:

     1. Listing the CA's status in the registry's public operational reporting, as in step 4 of (#enforcement-escalation).
     2. Offering to move the resource holder to the registry's hosted CA service. The resource holder may decline.
     3. Requiring, as a condition of continued certification, that the CA publish through the registry's publication service [@RFC8181]. The CA keeps its keys and its own issuance; only the repository moves. Section 5.4 of [@I-D.ietf-sidrops-publication-server-bcp] recommends this arrangement for small repositories that serve a single CA.

   - Registry operators **SHOULD** require a period of stable operation before lifting restrictions applied under the previous item. Flapping alone is not grounds for revocation: a flapping CA still makes a current manifest and CRL available at intervals, so it does not meet the revocation condition in (#dead-ca-management).

## Dead CA Management

Persistently non-functional CAs create significant waste in the RPKI ecosystem and **MUST** be managed through clear lifecycle policies.

### Detection Criteria

A CA **SHOULD** be considered persistently non-functional if:

   - No current manifest and CRL could be retrieved and validated for more than 60 days, counted from the last successful retrieval and validation. This measures how long no valid, current manifest and CRL have been available. It differs from the Update Freshness metric of [@I-D.fu-sidrops-rpki-repositories-monitoring], which measures time since the last observed repository update and does not consider whether the published manifest and CRL are valid.
   - Multiple publication points are consistently unreachable
   - Published objects consistently fail validation
   - No response to operational communications for extended periods

### Registry Operator Actions

   - Registry operators **MUST** implement automated monitoring to detect persistently non-functional CAs.
   - Registry operators **MUST** make reasonable efforts to contact CA operators before taking revocation actions.
   - Registry operators **SHOULD** revoke the delegation of a CA whose current manifest and CRL could not be retrieved and validated for more than 60-90 days. The period is counted from the last time a current manifest and CRL were retrieved and validated, not from the first contact attempt, so the contact required above takes place within it. Adopted regional practice varies within this range: two months under [@APNIC-PROP166], which APNIC applies as 60 days, and three months under [@RIPE-2025-02], which the RIPE NCC's impact analysis applies as 90 days.
   - Registry operators **MUST** provide clear communication about revocation policies and procedures to CA operators.

## Performance Issues

A slow publication point delays every relying party that fetches from it, and timeouts can cause relying parties to fall back to stale cached data. [@I-D.ietf-sidrops-publication-server-bcp] calls for the publication service to be highly available and monitored but does not set specific numeric targets; the following give registry operators a concrete baseline to adopt or adjust.

### Performance Standards

   - Publication points **SHOULD** respond to HTTP requests within 10 seconds under normal conditions.
   - Publication points **SHOULD** support concurrent connections from multiple validators without degradation.
   - Object retrieval **SHOULD** complete within 30 seconds for typical repository sizes.
   - CA operators **SHOULD** implement caching mechanisms to reduce server load and improve response times.

### Monitoring and Remediation

   - CA operators **MUST** measure the response time and error rate of each publication point at least once per hour, the refresh interval commonly used by relying parties, and **SHOULD** measure at least every 15 minutes so that flapping shorter than one hour (see (#flapping-ca-detection-and-mitigation)) is detectable.

   - CA operators **SHOULD** also measure publication latency, the time from submitting an object to its appearance in the public repository, by tracking the expected and observed appearance of re-issued objects as described in Section 3.2 of [@I-D.ietf-sidrops-publication-server-bcp].

   - CA operators **SHOULD** implement automated alerting for performance degradation.

   - CA operators **MUST** maintain a documented procedure for responding to performance alerts that names an on-call contact and a target time to begin remediation. A target of one hour is **RECOMMENDED**, matching the hot-standby takeover time in (#availability-and-reliability-standards).

# Monitoring and Alerting Framework

## Core Health Indicators

The monitoring guidance in this section is built around a common set of externally-observable health indicators, consistent with metrics formalized in documents such as [@I-D.fu-sidrops-rpki-repositories-monitoring]:

   - Publication point reachability and response time
   - Manifest freshness relative to its validity window
   - Frequency and duration of unreachable states, and repeated transitions between reachable and unreachable states (see (#flapping-ca-detection-and-mitigation))
   - Object and manifest consistency: referenced objects present, hashes valid, no orphaned or missing objects
   - Validator-side fetch failures and the resource impact they impose on relying parties

CA operators, registry operators, and validator operators each observe these indicators from a different vantage point. The following subsections specify what each **MUST** or **SHOULD** monitor and act on.

## CA Operator Self-Monitoring

Delegated CA operators **MUST** implement comprehensive monitoring of their infrastructure and operations, covering the indicators in (#core-health-indicators) from the CA's own vantage point.

### Required Monitoring Metrics

   - Publication point availability and response time from multiple geographic locations, including from outside the operator's own network, for example with a canary relying party as described in Section 5.3 of [@I-D.ietf-sidrops-publication-server-bcp]
   - Manifest freshness and validity period remaining
   - Object count and repository size trends over time
   - Certificate expiration schedules and renewal status
   - Error rates and failure patterns across all services
   - Infrastructure resource utilization (CPU, memory, disk, network)

### Alerting Requirements

CA operators **MUST** implement alerting for:

   - Publication point failures (immediate notification)
   - Manifest aging beyond an operator-defined threshold (commonly a few hours)
   - Certificate expiration warnings at multiple intervals before expiry (for example, 30, 7, and 1 days)
   - Anomalous traffic patterns or potential attacks
   - Infrastructure failures or resource exhaustion

Monitoring Infrastructure:

   - CA operators **SHOULD** implement redundant monitoring systems to prevent single points of failure.
   - CA operators **SHOULD** use external monitoring services to detect outages from validator perspectives.
   - CA operators **SHOULD** maintain historical monitoring data for trend analysis and capacity planning.

## Registry Operator Monitoring

   Registry operators **MUST** implement monitoring systems to oversee all delegated CAs under their authority, covering the indicators in (#core-health-indicators) aggregated across the delegated CA population.

### Monitoring Scope

Registry operators **MUST** monitor:

   - Availability and response times for all delegated CA publication point
   - Manifest publication frequency and consistency
   - Object validation status and error patterns
   - Validator impact metrics (fetch attempts, success rates, timing)
   - Compliance with operational guidelines and policies

### Automated Detection

Registry operators **SHOULD** implement automated detection of:

   - Dead CAs (extended periods of non-functionality)
   - Flapping CAs (rapid state changes)
   - Performance degradation trends
   - Policy violations or operational anomalies

Reporting and Communication:

   - Registry operators **SHOULD** provide operational dashboards for CA operators to monitor their own performance.
   - Registry operators **SHOULD** publish aggregate ecosystem health metrics.
   - Registry operators **MUST** maintain communication channels for urgent operational issues.

## Validator-side Monitoring

   RPKI validator operators are encouraged to implement monitoring that
   can help identify problematic CAs, observing the indicators in (#core-health-indicators) from the relying-party vantage point. [@I-D.fu-sidrops-rpki-repositories-monitoring] defines a candidate set of externally-observable repository-health metrics (reachability, availability, content-integrity, and churn ratios) that validator operators **MAY** adopt as a starting point for the metrics below.

### Recommended Metrics

   - Per-CA fetch success rates and timing
   - Manifest validation patterns and frequency
   - Repository size and change detection
   - Error categorization and frequency analysis
   - Resource consumption per CA

### Community Reporting

   - Validator operators **SHOULD** report persistent CA issues to registry operators.
   - Validator operators **MAY** implement automated reporting of severe CA performance issues.
   - Registry operators **SHOULD** provide mechanisms for community feedback on CA operations.

# CA Lifecycle Management

## Pre-Delegation Requirements

Registry operators **MUST** establish clear requirements for CA delegation to ensure operational readiness.

### Technical Requirements

Before approving delegation requests, registry operators **SHOULD** verify:

   - Stable infrastructure demonstrated for minimum 30-day period
   - Implementation of monitoring and alerting systems
   - Documented operational procedures and emergency contacts
   - Backup and recovery capabilities with tested procedures
   - Adequate technical expertise and operational resources

Documentation Requirements:

   - CA operators **MUST** provide detailed operational procedures
   - CA operators **MUST** maintain current emergency contact information
   - CA operators **MUST** document backup and disaster recovery procedures
   - CA operators **SHOULD** provide capacity planning and scaling documentation

Validation Process:

   - Registry operators **SHOULD** implement technical validation of CA infrastructure before delegation.
   - Registry operators **MAY** require probationary periods for new delegations with enhanced monitoring.
   - Registry operators **SHOULD** provide operational guidance and training resources for new CA operators.

## Ongoing Operational Standards

Delegated CA operators **MUST** maintain high operational standards throughout the lifecycle of their delegation.

### Operational Disciplines:

   - CA operators **MUST** implement regular infrastructure maintenance windows with advance notification to registry operators.
   - CA operators **MUST** implement proactive certificate renewal procedures; initiating renewal at least 30 days before expiration is **RECOMMENDED**.
   - CA operators **MUST** follow change management procedures for all infrastructure updates.
   - CA operators **MUST** maintain incident response plans and communication procedures.

### Reporting Requirements

   - CA operators **SHOULD** provide regular operational reports to registry operators.
   - CA operators **MUST** report significant incidents or outages to registry operators promptly; within 24 hours is **RECOMMENDED**.
   - CA operators **SHOULD** participate in operational reviews and community engagement activities.

### Continuous Improvement

   - CA operators **SHOULD** regularly review and update operational procedures.
   - CA operators **SHOULD** implement lessons learned from incidents and outages.
   - CA operators **SHOULD** stay current with RPKI operational best practices and security recommendations.

## Graceful Shutdown Procedures

CA operators planning to discontinue operations **MUST** follow established procedures to minimize ecosystem disruption.

### Planning Requirements

For planned CA retirement:

   - CA operators **MUST** provide advance notice to registry operators and affected communities; a minimum of 90 days is **RECOMMENDED**.
   - CA operators **MUST** coordinate with registry operators on migration procedures for dependent resources.
   - CA operators **SHOULD** gradually reduce certificate validity periods to facilitate migration.
   - CA operators **MUST** maintain service levels during the shutdown transition period.

### Migration Support

   - Registry operators **SHOULD** provide migration assistance and alternative delegation options.
   - CA operators **SHOULD** provide technical assistance for resource migration where possible.
   - Registry operators **MUST** ensure continuity of service for affected resources during transition.

### Final Procedures

   - CA operators **MUST** revoke all issued certificates in an orderly manner.
   - CA operators **MUST** coordinate final revocation and cleanup procedures with registry operators.
   - Registry operators **MUST** update delegation records and hierarchy information.

# Registry Operator Responsibilities

## Monitoring and Enforcement

Registry operators bear responsibility for oversight of delegated CAs and enforcement of operational standards.

### Monitoring Infrastructure

Registry operators **MUST** implement the monitoring capabilities described in (#registry-operator-monitoring), and **MUST** additionally establish clear Service Level Agreements (SLAs) and associated enforcement procedures for delegated CAs.

### Enforcement Escalation

Registry operators **SHOULD** implement progressive enforcement:

   1. Automated monitoring alerts and initial operator notification
   2. Formal operator notification within 24-48 hours of issue detection
   3. An observation period allowing the operator to respond and remediate before further escalation
   4. Public visibility of persistent issues within one week
   5. Revocation, as described in (#dead-ca-management), once no current manifest and CRL have been retrieved and validated for more than 60-90 days, counted from the last successful retrieval and validation

The specific timeframes **MAY** be adjusted based on the severity of the operational issue and its impact on the RPKI ecosystem.

### Documentation and Communication

   - Registry operators **MUST** maintain clear documentation of monitoring criteria and enforcement procedures.
   - Registry operators **MUST** provide regular communication about enforcement actions and their rationale.
   - Registry operators **SHOULD** coordinate enforcement actions with other registry operators when appropriate.

## Support and Community Engagement

Registry operators **SHOULD** provide comprehensive support for delegated CA operators.

### Support Services

   - Registry operators **SHOULD** maintain comprehensive operational guidance documentation.
   - Registry operators **SHOULD** provide training and certification programs for CA operators.
   - Registry operators **SHOULD** maintain community forums and troubleshooting resources.
   - Registry operators **SHOULD** conduct regular operational reviews and provide feedback to CA operators.

### Community Coordination

   - Registry operators **SHOULD** coordinate with other registry operators on operational standards and procedures.
   - Registry operators **SHOULD** participate in operational working groups and standards development.
   - Registry operators **SHOULD** share operational experience and lessons learned with the broader community.

# Implementation Considerations

## Deployment Strategies

Organizations implementing these guidelines **SHOULD** consider phased deployment approaches.

### Phased Implementation

Phase 1: Establish monitoring and measurement baseline

   - Implement comprehensive monitoring systems
   - Establish baseline metrics for current operations
   - Begin collecting data on CA performance and validator impact

Phase 2: Implement basic operational standards

   - Deploy availability and reliability requirements
   - Establish publication discipline practices
   - Implement automated alerting and response procedures

Phase 3: Advanced operational features

   - Deploy advanced monitoring and analytics
   - Implement predictive failure detection
   - Establish community reporting and feedback mechanisms

Coordination Requirements:

   - Registry operators **SHOULD** coordinate implementation timelines with CA operators.
   - Registry operators **SHOULD** provide adequate notice for new requirements and enforcement procedures.
   - CA operators **SHOULD** plan infrastructure upgrades to meet new requirements within reasonable timeframes.

## Tooling and Automation

Effective implementation of these guidelines requires appropriate tooling and automation.

Recommended Tools:

   - RPKI validator software for continuous validation testing
   - Monitoring systems with RPKI-specific metrics and alerting, potentially built on a canonical cache representation such as [@I-D.ietf-sidrops-rpki-ccr] for audit and analytics pipelines
   - Configuration management systems for consistent deployments
   - Automated backup and recovery systems

Open Source Resources:

   - CA operators **SHOULD** leverage existing open source RPKI tools where appropriate.
   - The community **SHOULD** develop and maintain reference implementations of monitoring and validation tools.
   - Registry operators **SHOULD** contribute to open source tooling development.

Integration Considerations:

   - Tools **SHOULD** integrate with existing operational infrastructure.
   - Monitoring systems **SHOULD** provide standard APIs for integration with other operational tools.
   - CA operators **SHOULD** implement automation carefully to avoid creating new failure modes.

# IANA Considerations

This document has no IANA actions.

# Security Considerations

Implementation of these operational guidelines has several security implications that **MUST** be carefully considered.

Operational Security

   - Enhanced monitoring may expose operational details that could be useful to attackers.
   - Automated systems **MUST** be secured against manipulation or abuse.
   - Emergency procedures **MUST** balance rapid response with security controls.
   - Key management and rotation procedures **MUST** be maintained even during operational issues.

Ecosystem Security

   - Revocation procedures **MUST NOT** be exploitable for denial of service attacks.
   - Monitoring systems **MUST** be protected against false reporting or manipulation.
   - Community reporting mechanisms **MUST** prevent abuse while encouraging legitimate feedback.
   - The health indicators in (#core-health-indicators) are, by design, externally observable, which also makes them externally influenceable: an adversary able to selectively degrade a specific validator's or vantage point's connectivity to a legitimate CA's repository could manufacture a false flapping or dead-CA signal. Registry operators **SHOULD** corroborate signals from multiple independent vantage points before acting on them, particularly before revocation.
   - Fronting a publication point with a CDN (see (#availability-and-reliability-standards)) places a third party between the CA and relying parties. The CDN cannot alter signed RPKI objects undetected, but RRDP notification files are unsigned, so a misconfigured or compromised CDN can serve stale or incomplete repository state, delaying the visibility of revocations and new objects until the affected manifests and CRLs pass their next update times. The CDN also observes relying-party fetch patterns and timing. CA operators using a CDN **SHOULD** keep the cache lifetime of RRDP notification files short relative to their manifest update interval, and **SHOULD** treat the CDN operator's request logs as a disclosure of relying-party information when choosing a provider.

Privacy Considerations

   - Monitoring data may contain sensitive operational information.
   - Public reporting of CA issues **MUST** balance transparency with operational privacy.
   - Contact information and communication procedures **MUST** be protected appropriately.

Risk Management

   - Organizations **MUST** balance operational requirements with security controls.
   - Incident response procedures **MUST** account for potential security implications.
   - Regular security reviews **SHOULD** be conducted for operational systems and procedures.
   - Allowing smaller operators to forgo redundant, geographically diverse infrastructure (see (#availability-and-reliability-standards)) expands the population of delegated CAs that are individually single points of failure. This is a deliberate trade-off between operational flexibility and ecosystem-wide resilience; registry operators **SHOULD** weigh it when setting their own infrastructure expectations.

{backmatter}

<reference anchor='APNIC-PROP166' target='https://www.apnic.net/community/policy/proposals/prop-166/'>
    <front>
        <title>prop-166: Revocation of Persistently Non-functional RPKI Certification Authorities</title>
        <author>
            <organization>APNIC</organization>
        </author>
        <date year='2025'/>
    </front>
    <refcontent>Reached consensus at APNIC 60 (11 September 2025); Executive Council endorsed 4 December 2025; technical implementation complete as of 11 February 2026, pending CPS/RPKI ToC documentation updates</refcontent>
</reference>

<reference anchor='RIPE-2025-02' target='https://www.ripe.net/community/policies/proposals/2025-02/'>
    <front>
        <title>2025-02: Revocation of Persistently Non-functional Delegated RPKI CAs</title>
        <author>
            <organization>RIPE NCC</organization>
        </author>
        <date year='2025'/>
    </front>
    <refcontent>Accepted 15 October 2025; published as RIPE Document ripe-847</refcontent>
</reference>

<reference anchor='DEAD-CA' target='https://console.rpki-client.org/nonfunc.html'>
    <front>
        <title>Non-functional RPKI Certification Authorities</title>
        <author initials='J.' surname='Snijders' fullname='Job Snijders'>
            <address>
                <email>job@sobornost.net</email>
                <uri>https://sobornost.net/~job/</uri>
            </address>
        </author>
        <date year='2025' month="Sep" day="2"/>
    </front>
</reference>

<reference anchor="CURE-NDSS24" target="https://dx.doi.org/10.14722/ndss.2024.241093">
  <front>
    <title>The CURE to Vulnerabilities in RPKI Validation</title>
    <author fullname="Donika Mirdita" initials="D." surname="Mirdita"/>
    <author fullname="Haya Schulmann" initials="H." surname="Schulmann"/>
    <author fullname="Niklas Vogel" initials="N." surname="Vogel"/>
    <author fullname="Michael Waidner" initials="M." surname="Waidner"/>
    <date month="February" year="2024"/>
  </front>
  <seriesInfo name="In Proceedings of" value="the Network and Distributed System Security (NDSS) Symposium 2024"/>
</reference>

<reference anchor="RP-CURE" target="https://github.com/rp-cure/rp-cure">
  <front>
    <title>CURE: RPKI Publication Point Emulator and Vulnerability Testing Tool</title>
    <author>
      <organization>Fraunhofer SIT and ATHENE Center for Applied Cybersecurity Research</organization>
    </author>
    <date year="2023"/>
  </front>
  <seriesInfo name="GitHub Repository" value="rp-cure/rp-cure"/>
</reference>

# GITHUB

This I-D and related documents, code and AI analysis are available at https://github.com/IEISI-ORG/bcp-rpki-ca-prop .
