import 'package:supabase/supabase.dart';

void main() async {
  final supabaseUrl = 'https://vwxatsubhqcztckxfevw.supabase.co';
  final supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZ3eGF0c3ViaHFjenRja3hmZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjI0NDEsImV4cCI6MjA5NDQ5ODQ0MX0.9LwS72Xw-rqo2qv2mX5lrlC3DBRedM84wOUjzQ8N5pk';
  
  // Create a supabase client
  final supabase = SupabaseClient(supabaseUrl, supabaseKey);

  try {
    final response = await supabase.auth.signUp(
      email: 'owner2@banglewala.com',
      password: 'password123',
    );
    print('Signup successful: ${response.user?.id}');
  } catch (e) {
    print('Signup failed: $e');
  }
}
