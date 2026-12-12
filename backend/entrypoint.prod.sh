#!/bin/sh

# The image contains no package manager, so node runs the package.json scripts
# itself.
echo "Applying the database migrations..."
node --run prod:migrate

echo "Starting the application..."
exec node --run start:prod
