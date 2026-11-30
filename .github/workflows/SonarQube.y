name: Cinnova AI-powered PR Review 
 
on:
 pull_request:
   types: [opened, synchronize, reopened]

jobs:
 sonar:
    name: Sonarqube Scan (SAST, Code Bugs, and Secrets)
    runs-on: ubuntu-latest
    env:
      SONAR_HOST_URL: ${{ secrets.SONAR_HOST_URL }}
      SONAR_TOKEN: ${{ secrets.SONAR_TOKEN }}
      PROJECT_KEY: ${{ github.repository_owner }}_${{ github.event.repository.name }}
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      - name: Run SonarQube Scan
        uses: SonarSource/sonarqube-scan-action@v6
        with:
          args: >
            -Dsonar.projectKey=${{ env.PROJECT_KEY }}
            -Dsonar.projectName=${{ github.event.repository.name }}
            -Dsonar.sources=.
            -Dsonar.host.url=${{ env.SONAR_HOST_URL }}
      - name: Download Script from S3 - Run Horusec Scanner
        run: |
          #!/bin/sh
          echo "Fetching issues for $PROJECT_KEY"
          
          # Fetch BUGs and VULNERABILITIES for this project
          curl -s -u "$SONAR_TOKEN:" \
            "$SONAR_HOST_URL/api/issues/search?components=$PROJECT_KEY&types=BUG,VULNERABILITY&ps=500" \
            -o sonar-bugs-vuln.json
          
          # Fetch BLOCKER code smells
          curl -s -u "$SONAR_TOKEN:" \
            "$SONAR_HOST_URL/api/issues/search?components=$PROJECT_KEY&types=CODE_SMELL&severities=BLOCKER&ps=500" \
            -o sonar-blocker.json
          
          # Filter relevant fields safely
          jq '[.issues // [] | .[] | {file: .component, line: .line, severity: .severity, message: .message}]' \
            sonar-bugs-vuln.json > sonar-bugs-vuln-filtered.json
          
          # Fetch security hotspots for this project
          curl -s -u "$SONAR_TOKEN:" \
            "$SONAR_HOST_URL/api/hotspots/search?project=$PROJECT_KEY" \
            -o sonar-security-hotspots.json

      - name: Upload JSON reports
        uses: actions/upload-artifact@v4
        with:
          name: Sonarqube Reports
          path: |
            sonar-bugs-vuln-filtered.json
            sonar-security-hotspots.json
            sonar-blocker.json
